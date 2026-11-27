// Christmas costume pieces for the original wizard models (local theme only):
// Santa hats, fur bands, pompoms, rings and holly, and recolouring of parts of
// the model. Everything is built once when a model loads, in the local space
// of the bone that carries it, so it follows every existing animation.
//
// Performance: pieces share textures (one per colour) and `mergeParts` turns
// every colour into a single body part, so a costume costs one draw call per
// colour. Recolouring moves existing triangles instead of adding any.
module xmas.costume;

import saxs : Saxs, BodyPart, Position, Vertex;
import dlib.math : Vector2f, Vector3f, cross, dot;
import dlib.image : image, SuperImage;
import std.math : cos, sin, pow, PI, abs, sqrt;
import std.algorithm : min, max;

/// One Santa hat fitted to a wizard. Everything is in the local space of the
/// bone that carries it (like the model's own vertices), so it follows every
/// existing animation of that bone.
struct SantaHat{
	int bone;                        // bone that carries the hat (head, or a hood)
	Vector3f base;                   // centre of the bottom of the fur band
	Vector3f up=Vector3f(0,0,1);     // the hat's axis where it leaves the band
	Vector3f front=Vector3f(0,1,0);  // towards the face
	float width=0.16f, depth=0.16f;  // radii of the band: across and front to back
	float length=0.40f;              // length of the red cloth from the band to the tip
	Vector3f fall=Vector3f(1,0,0);   // direction the tip flops towards
	float flop=0.55f;                // 0 stands up, 0.5 tip points sideways, 1 tip points down
	float bendStart=0.0f;            // part of the cloth that stands straight before it bends
	float band=0.075f;               // height of the fur band
	float pompom=0.055f;             // radius of the pompom
	float folds=0.05f;               // depth of the cloth folds, relative to its radius
	float fullness=0.0f;             // extra width of the cloth above the band
	float slump=0.0f;                // flattens the hanging part (soft cloth)
	Vector3f cloth=Vector3f(0.804f,0.055f,0.086f); // colour of the cloth
	Vector3f trim=Vector3f(1,1,1);   // tint of the fur band
	Vector3f bobble=Vector3f(1,1,1); // tint of the pompom
	int segments=16;                 // points around the band and the cloth
}

void addSantaHat(B)(ref Saxs!B model,SantaHat hat,bool onlyBand=false,bool onlyPompom=false){
	auto segments=hat.segments;
	auto up=hat.up.normalized, front=hat.front-up*dot(hat.front,up);
	if(front.length<1e-4f) front=abs(up.x)<0.9f?cross(up,Vector3f(1,0,0)):cross(up,Vector3f(0,1,0));
	front=front.normalized;
	auto side=cross(front,up).normalized; // side x front = up: rings run counterclockwise around up
	auto fall=hat.fall-up*dot(hat.fall,up);
	fall=fall.length>1e-4f?fall.normalized:side; // a fall along the axis means no preferred side
	auto axis=cross(up,fall).normalized;
	Vector3f turn(Vector3f v,float angle){ // Rodrigues rotation about axis
		auto c=cos(angle),s=sin(angle);
		return v*c+cross(axis,v)*s+axis*(dot(axis,v)*(1-c));
	}
	// Smooth "fluff" used for the fur band and the pompom.
	static float fluff(float a,float b){
		return 0.55f*sin(7*a+2.1f*b)+0.30f*sin(13*a-3.7f*b+1.3f)+0.15f*sin(23*a+5.3f*b+0.4f);
	}

	// Fur band: a soft roll around the base, slightly sunk into the head.
	if(!onlyPompom){
		static immutable float[2][] profile=[[-0.25f,0.90f],[0.0f,1.0f],[0.5f,1.11f],[1.0f,1.0f],[1.06f,0.86f]];
		Vector3f[][] rings;
		foreach(r,p;profile){
			Vector3f[] ring;
			foreach(i;0..segments){
				auto a=cast(float)(2*PI*i/segments);
				auto k=p[1]*(1+((r>0&&r+1<profile.length)?0.035f*fluff(a,r):0));
				ring~=hat.base+up*(p[0]*hat.band)+side*(hat.width*k*cos(a))+front*(hat.depth*k*sin(a));
			}
			rings~=ring;
		}
		addSurface!B(model,hat.bone,rings,furTexture!B(hat.trim),1.0f);
	}

	// Red cloth: rings along a spine that leaves the band along `up` and bends towards `fall`.
	Vector3f tip=hat.base,tipDirection=up;
	if(onlyPompom) tip=hat.base;
	else if(!onlyBand){
		enum steps=10;
		auto start=hat.base+up*(0.72f*hat.band);
		auto position=start;
		Vector3f[][] rings;
		foreach(j;0..steps+1){
			auto s=cast(float)j/steps;
			auto bendS=max(0.0f,(s-hat.bendStart)/(1-hat.bendStart));
			auto angle=hat.flop*PI*pow(bendS,1.6f);
			auto direction=turn(up,angle);
			if(j){
				auto previous=cast(float)(j-1)/steps;
				auto bendP=max(0.0f,(previous-hat.bendStart)/(1-hat.bendStart));
				auto mid=turn(up,hat.flop*PI*pow(0.5f*(bendP+bendS),1.6f));
				position+=mid*(hat.length/steps);
			}
			auto e1=turn(side,angle),e2=turn(front,angle);
			auto taper=pow(1-s,0.85f)*(1+hat.fullness*sin(PI*min(1.0f,s*1.6f)))+0.05f*s;
			auto rw=0.96f*hat.width*taper,rd=0.96f*hat.depth*taper;
			Vector3f[] ring;
			foreach(i;0..segments){
				auto a=cast(float)(2*PI*i/segments);
				auto fold=1+hat.folds*sin(5*a+3.1f*s)*sin(PI*min(1.0f,s*1.3f))+0.5f*hat.folds*sin(9*a-4.0f*s)*s;
				auto across=rw*cos(a)*fold, along=rd*sin(a)*fold;
				// The hanging part sags: squash it along the bend plane.
				auto sag=1-hat.slump*bendS;
				auto e1Part=e1*across, e2Part=e2*along;
				auto offset=e1Part+e2Part;
				auto inPlane=turn(fall,angle); // normal of the spine inside the bend plane
				auto d=dot(offset,inPlane);
				offset-=inPlane*(d*(1-sag));
				ring~=position+offset;
			}
			rings~=ring;
			tip=position; tipDirection=direction;
		}
		addSurface!B(model,hat.bone,rings,clothTexture!B(hat.cloth),2.0f);
	}

	// Pompom at the tip.
	if(hat.pompom>0 && !onlyBand){
		// Small pompoms (buttons, bells) need far fewer points than a hat's.
		auto pomSegments=hat.pompom<0.035f?8:10,rows=pomSegments/2+1;
		auto centre=tip+tipDirection*(0.45f*hat.pompom);
		auto e1=turn(side,hat.flop*PI),e2=turn(front,hat.flop*PI);
		Vector3f[][] rings;
		foreach(r;0..rows+1){
			auto polar=cast(float)(PI*r/rows);
			Vector3f[] ring;
			foreach(i;0..pomSegments){
				auto a=cast(float)(2*PI*i/pomSegments);
				auto radius=hat.pompom*(1+0.09f*fluff(a,3*polar)*sin(polar));
				ring~=centre+tipDirection*(-cos(polar)*radius)+(e1*cos(a)+e2*sin(a))*(sin(polar)*radius);
			}
			rings~=ring;
		}
		addSurface!B(model,hat.bone,rings,furTexture!B(hat.bobble),1.0f);
	}
}

/// Adds rings (each `segments` points, counterclockwise around the direction
/// the rings advance in) as one textured, smooth-shaded body part.
private void addSurface(B)(ref Saxs!B model,int bone,Vector3f[][] rings,B.Texture texture,float vRepeat){
	auto segments=cast(int)rings[0].length;
	auto first=cast(int)model.positions.length;
	foreach(ring;rings) foreach(p;ring) model.positions~=Position(bone,p,1.0f,Vector3f(0,0,0));
	BodyPart!B part;
	part.texture=texture;
	foreach(r,ring;rings) foreach(i;0..segments+1) // the seam repeats the first point with u=1
		part.vertices~=Vertex([first+cast(int)(r*segments+i%segments)],
			Vector2f(cast(float)i/segments,vRepeat*r/(rings.length-1)));
	auto normals=new Vector3f[rings.length*segments];
	normals[]=Vector3f(0,0,0);
	foreach(r;0..rings.length-1) foreach(i;0..segments){
		auto a=cast(uint)(r*(segments+1)+i),b=a+1,c=a+segments+1,d=c+1;
		part.faces~=[a,b,d];
		part.faces~=[a,d,c];
		auto pa=rings[r][i],pb=rings[r][(i+1)%segments],pc=rings[r+1][i],pd=rings[r+1][(i+1)%segments];
		auto n1=cross(pb-pa,pd-pa),n2=cross(pd-pa,pc-pa);
		foreach(k;[r*segments+i,r*segments+(i+1)%segments,(r+1)*segments+(i+1)%segments]) normals[k]+=n1;
		foreach(k;[r*segments+i,(r+1)*segments+(i+1)%segments,(r+1)*segments+i]) normals[k]+=n2;
	}
	foreach(k,n;normals){
		// Poles of a sphere get no area: use the direction away from the ring's centre.
		if(n.length<1e-9f) n=Vector3f(0,0,1);
		model.positions[first+k].normal=n.normalized;
	}
	model.bodyParts~=part;
}

/// Textures are made once per colour and shared by every piece that uses
/// them, so pieces of one colour can be merged into a single body part.
private B.Texture cached(B)(string kind,Vector3f c,B.Texture delegate() make){
	static B.Texture[string] textures;
	import std.format : format;
	auto key=format("%s %.3f %.3f %.3f",kind,c.x,c.y,c.z);
	if(auto t=key in textures) return *t;
	return textures[key]=make();
}

B.Texture furTexture(B)(Vector3f tint=Vector3f(1,1,1)){
	return cached!B("fur",tint,()=>makeFurTexture!B(tint));
}

B.Texture clothTexture(B)(Vector3f color=Vector3f(0.804f,0.055f,0.086f)){
	return cached!B("cloth",color,()=>makeClothTexture!B(color));
}

private B.Texture makeFurTexture(B)(Vector3f tint){
	auto fur=image(32,32,4);
	auto pixels=fur.data;
	foreach(y;0..32) foreach(x;0..32){
		auto tuft=8.0f*sin(x*1.9f+2.0f*sin(y*0.7f))+6.0f*sin(y*1.3f+x*0.4f);
		auto noise=cast(float)((x*37+y*61+(x*y)%23)%17)-8.0f;
		auto shade=cast(ubyte)max(0.0f,min(255.0f,236+tuft+noise));
		auto p=(y*32+x)*4;
		pixels[p]=cast(ubyte)(shade*tint.x); pixels[p+1]=cast(ubyte)(shade*tint.y); pixels[p+2]=cast(ubyte)((shade-6)*tint.z); pixels[p+3]=255;
	}
	return B.makeTexture(fur,false);
}

private B.Texture makeClothTexture(B)(Vector3f color){
	// Deep red felt with soft lengthwise streaks.
	auto cloth=image(32,32,4);
	auto pixels=cloth.data;
	foreach(y;0..32) foreach(x;0..32){
		auto streak=0.07f*sin(x*PI*2*4/32+0.8f*sin(y*0.4f))+0.03f*sin(x*PI*2*9/32+y*0.2f);
		auto noise=0.025f*(cast(float)((x*53+y*29+(x*y)%13)%11)/5.0f-1);
		auto k=1+streak+noise;
		auto p=(y*32+x)*4;
		pixels[p]=cast(ubyte)min(255.0f,255*color.x*k); pixels[p+1]=cast(ubyte)min(255.0f,255*color.y*k);
		pixels[p+2]=cast(ubyte)min(255.0f,255*color.z*k); pixels[p+3]=255;
	}
	return B.makeTexture(cloth,false);
}

/// Rest-pose position of a point given in one bone's local space, in another bone's space.
Vector3f moveToBone(B)(ref Saxs!B model,Vector3f point,int from,int to){
	return point+restPosition(model,from)-restPosition(model,to);
}

private Vector3f restPosition(B)(ref Saxs!B model,int bone){
	auto result=Vector3f(0,0,0);
	for(size_t i=bone;;i=model.bones[i].parent){
		result+=model.bones[i].position;
		if(i==0||model.bones[i].parent==i) break;
	}
	return result;
}

/// A fur band on its own (around a horn or another hat).
void addFurBand(B)(ref Saxs!B model,int bone,Vector3f base,Vector3f up,Vector3f front,float width,float depth,float band,
	Vector3f tint=Vector3f(1,1,1)){
	SantaHat hat={bone:bone,base:base,up:up,front:front,width:width,depth:depth,band:band,length:0,pompom:0,trim:tint};
	addSantaHat!B(model,hat,true);
}

/// A pompom on its own.
void addPompom(B)(ref Saxs!B model,int bone,Vector3f centre,Vector3f axis,float radius,Vector3f tint=Vector3f(1,1,1)){
	SantaHat hat={bone:bone,base:centre-axis.normalized*(0.45f*radius),up:axis,length:0,pompom:radius,flop:0,bobble:tint};
	addSantaHat!B(model,hat,false,true);
}

/// A test on one face of the original model: its three corners (weighted
/// rest positions in the chosen bone's local space) and the bone that carries
/// most of each corner.
alias FaceTest=bool delegate(Vector3f[3] corners,int[3] bones);

/// The common case: every corner must pass.
FaceTest everyCorner(bool delegate(Vector3f,int) keep){
	return (Vector3f[3] p,int[3] b){ foreach(k;0..3) if(!keep(p[k],b[k])) return false; return true; };
}

private bool delegate(uint[3]) facePicker(B)(ref Saxs!B model,BodyPart!B* part,int bone,FaceTest keep){
	auto origin=restPosition(model,bone);
	auto absolute=new Vector3f[model.bones.length];
	foreach(i;0..model.bones.length) absolute[i]=restPosition(model,cast(int)i);
	auto positions=model.positions;
	return (uint[3] face){
		Vector3f[3] corners; int[3] bones;
		foreach(k,corner;face){
			auto p=Vector3f(0,0,0);
			int main=-1; float weight=-1;
			foreach(r;part.vertices[corner].indices){
				p+=positions[r].weight*(positions[r].offset+absolute[positions[r].bone]);
				if(positions[r].weight>weight){ weight=positions[r].weight; main=positions[r].bone; }
			}
			corners[k]=p-origin; bones[k]=main;
		}
		return keep(corners,bones);
	};
}

/// Recolours the picked faces of an existing part (a horn, a hat, a tunic):
/// they move into a new part with our texture, so nothing is added and
/// nothing of the original can show through.
/// What `recolor` moved, in the rest pose relative to `bone`: every corner and
/// the corners on the edge between recoloured and kept faces (where a band goes).
struct Recolored{ Vector3f[] corners, boundary; }

Recolored recolor(B)(ref Saxs!B model,int partIndex,int bone,FaceTest keep,B.Texture texture=B.Texture.init){
	auto original=&model.bodyParts[partIndex];
	auto pick=facePicker!B(model,original,bone,keep);
	BodyPart!B part;
	part.texture=texture is B.Texture.init?clothTexture!B():texture;
	uint[uint] vertices; // original vertex -> new vertex
	uint[3][] kept;
	Recolored result;
	bool[uint] inKept,inPicked;
	auto origin=restPosition(model,bone);
	Vector3f rest(uint corner){
		auto p=Vector3f(0,0,0);
		foreach(r;original.vertices[corner].indices){
			auto q=model.positions[r];
			p+=q.weight*(q.offset+restPosition(model,q.bone));
		}
		return p-origin;
	}
	size_t keptSeamStart=0,keptSeam=0;
	foreach(f,face;original.faces){
		bool seam=f>=original.seamFaceStart&&f<original.seamFaceStart+original.seamFaceCount;
		if(!pick(face)){
			if(f<original.seamFaceStart) ++keptSeamStart;
			if(seam) ++keptSeam;
			kept~=face;
			foreach(corner;face) inKept[corner]=true;
			continue;
		}
		foreach(corner;face) inPicked[corner]=true;
		uint[3] moved;
		foreach(k,corner;face){
			if(auto v=corner in vertices){ moved[k]=*v; continue; }
			auto uv=original.vertices[corner].uv;
			moved[k]=vertices[corner]=cast(uint)part.vertices.length;
			part.vertices~=Vertex(original.vertices[corner].indices,Vector2f(uv.x*4,uv.y*4));
		}
		part.faces~=moved;
	}
	if(!part.faces.length) return result;
	foreach(corner,_;inPicked){
		auto p=rest(corner);
		result.corners~=p;
		if(corner in inKept) result.boundary~=p;
	}
	if(!kept.length){
		// Every face is picked: change the part's own texture instead of
		// leaving an empty part behind (an empty mesh must not be created).
		original.texture=part.texture;
		foreach(ref vertex;original.vertices) vertex.uv=Vector2f(vertex.uv.x*4,vertex.uv.y*4);
		return result;
	}
	// Seam triangles stay one block at the end of the original part.
	original.faces=kept;
	if(original.seamFaceCount){ original.seamFaceStart=keptSeamStart; original.seamFaceCount=keptSeam; }
	model.bodyParts~=part;
	return result;
}

/// A fur band over the edge of a recoloured area (it hides the jagged edge of
/// the model's triangles) and a pompom on the highest recoloured point.
void bandAndPompom(B)(ref Saxs!B model,int bone,Recolored area,Vector3f axis,Vector3f front,float pompom,
	Vector3f trim=Vector3f(1,1,1),Vector3f topAxis=Vector3f(0,0,0)){
	if(!area.boundary.length) return;
	auto n=axis.normalized,f=(front-n*dot(front,n)).normalized,s=cross(f,n).normalized;
	auto centre=Vector3f(0,0,0);
	foreach(p;area.boundary) centre+=p;
	centre/=area.boundary.length;
	float width=0,depth=0,low=float.max,high=-float.max;
	foreach(p;area.boundary){
		auto d=p-centre;
		width=max(width,abs(dot(d,s))); depth=max(depth,abs(dot(d,f)));
		low=min(low,dot(d,n)); high=max(high,dot(d,n));
	}
	// The band's roll bulges 11% beyond its radii and straddles the edge.
	auto band=max(0.05f,high-low+0.03f);
	addFurBand!B(model,bone,centre+n*(low-0.015f),n,f,width*0.98f,depth*0.98f,band,trim);
	if(pompom>0){
		// The tip is the highest point along `topAxis` (a hooked horn's tip is not the
		// farthest point along the horn's base direction).
		auto t=topAxis.length>0?topAxis.normalized:n;
		auto top=area.corners[0];
		foreach(p;area.corners) if(dot(p,t)>dot(top,t)) top=p;
		addPompom!B(model,bone,top+t*(0.35f*pompom),t,pompom);
	}
}

/// Merges the results of several recolor calls (one per part).
Recolored merge(Recolored[] areas){
	Recolored result;
	foreach(a;areas){ result.corners~=a.corners; result.boundary~=a.boundary; }
	return result;
}

/// Hides the picked faces of an existing part.
void removeFaces(B)(ref Saxs!B model,int partIndex,int bone,FaceTest keep){
	auto part=&model.bodyParts[partIndex];
	auto pick=facePicker!B(model,part,bone,keep);
	uint[3][] faces;
	size_t keptSeamStart=0,keptSeam=0;
	foreach(f,face;part.faces){
		if(pick(face)) continue;
		if(f<part.seamFaceStart) ++keptSeamStart;
		if(f>=part.seamFaceStart&&f<part.seamFaceStart+part.seamFaceCount) ++keptSeam;
		faces~=face;
	}
	part.faces=faces;
	if(part.seamFaceCount){ part.seamFaceStart=keptSeamStart; part.seamFaceCount=keptSeam; }
}

/// Diagonal stripes of two colours (an elf's sleeves).
B.Texture stripeTexture(B)(Vector3f a,Vector3f b){
	return cached!B("stripes",a*7+b,()=>makeStripeTexture!B(a,b));
}

private B.Texture makeStripeTexture(B)(Vector3f a,Vector3f b){
	auto stripes=image(32,32,4);
	auto pixels=stripes.data;
	foreach(y;0..32) foreach(x;0..32){
		auto c=((x+y)/8)%2?a:b;
		auto k=1+0.03f*(cast(float)((x*53+y*29)%11)/5.0f-1);
		auto p=(y*32+x)*4;
		pixels[p]=cast(ubyte)min(255.0f,255*c.x*k); pixels[p+1]=cast(ubyte)min(255.0f,255*c.y*k);
		pixels[p+2]=cast(ubyte)min(255.0f,255*c.z*k); pixels[p+3]=255;
	}
	return B.makeTexture(stripes,false);
}

/// Merges the body parts added since `first` that share a texture, so every
/// colour of the costume is one draw call per wizard.
void mergeParts(B)(ref Saxs!B model,size_t first){
	BodyPart!B[] merged;
	foreach(ref part;model.bodyParts[first..$]){
		BodyPart!B* target=null;
		foreach(ref m;merged) if(m.texture is part.texture){ target=&m; break; }
		if(!target){ merged~=part; continue; }
		auto offset=cast(uint)target.vertices.length;
		target.vertices~=part.vertices;
		foreach(face;part.faces) target.faces~=[face[0]+offset,face[1]+offset,face[2]+offset];
	}
	model.bodyParts=model.bodyParts[0..first]~merged;
}

/// A sprig of holly: leaves with spiky edges lying almost flat on a surface
/// whose outward normal is `outward`, and berries in the middle. `angles`
/// (degrees, in the surface plane, 0 = along `up`) and `sizes` give each leaf.
void addHolly(B)(ref Saxs!B model,int bone,Vector3f centre,Vector3f outward,Vector3f up,float size,
	const(float)[] angles=[100,200,25],const(float)[] sizes=[1,0.9f,0.7f]){
	auto n=outward.normalized;
	auto u=(up-n*dot(up,n)).normalized;
	auto t=cross(n,u).normalized;
	foreach(k,angle;angles){
		auto a=angle*cast(float)PI/180;
		auto along=(u*cos(a)+t*sin(a)).normalized,across=cross(n,along).normalized;
		addLeaf!B(model,bone,centre+along*(0.12f*size)+n*(0.01f*size),along,across,n,size*sizes[k]);
	}
	foreach(k;0..3){
		auto a=cast(float)(2*PI*k/3+0.5f);
		addBall!B(model,bone,centre+(u*cos(a)+t*sin(a))*(0.14f*size)+n*(0.16f*size),0.15f*size,
			clothTexture!B()); // the hat's own red: one draw call for cloth and berries
	}
}

private void addLeaf(B)(ref Saxs!B model,int bone,Vector3f base,Vector3f along,Vector3f across,Vector3f n,float size){
	enum steps=6;
	auto length=size,width=0.36f*size;
	// Outline: alternating spikes, a raised midrib (a shallow V) and a slight curl towards the tip.
	Vector3f point(int i,float side){
		auto s=cast(float)i/steps;
		auto w=width*pow(sin(PI*s),0.7f)*((i%2)?1.0f:0.6f)*side;
		auto lift=n*(0.12f*width*sin(PI*s)*(1-abs(side))-0.18f*length*s*s);
		return base+along*(length*s)+across*w+lift;
	}
	foreach(face;[1,-1]){ // both sides, each with its own normals
		BodyPart!B part;
		part.texture=leafTexture!B();
		auto first=cast(int)model.positions.length;
		foreach(i;0..steps+1) foreach(k,side;[-1.0f,0.0f,1.0f]){
			model.positions~=Position(bone,point(i,side),1.0f,n*face);
			part.vertices~=Vertex([first+cast(int)(i*3+k)],Vector2f(0.5f+0.5f*side,cast(float)i/steps));
		}
		foreach(i;0..steps) foreach(half;0..2){
			auto a=cast(uint)(i*3+half),b=a+1,c=a+3,d=c+1;
			if(face>0){ part.faces~=[a,b,d]; part.faces~=[a,d,c]; }
			else{ part.faces~=[a,d,b]; part.faces~=[a,c,d]; }
		}
		model.bodyParts~=part;
	}
}

/// A smooth ball (a berry, a bell).
void addBall(B)(ref Saxs!B model,int bone,Vector3f centre,float radius,B.Texture texture,int segments=8){
	auto rows=segments/2+1;
	Vector3f[][] rings;
	foreach(r;0..rows+1){
		auto polar=cast(float)(PI*r/rows);
		Vector3f[] ring;
		foreach(i;0..segments){
			auto a=cast(float)(2*PI*i/segments);
			ring~=centre+Vector3f(sin(polar)*cos(a),sin(polar)*sin(a),-cos(polar))*radius;
		}
		rings~=ring;
	}
	addSurface!B(model,bone,rings,texture,1.0f);
}

B.Texture leafTexture(B)(){
	return cached!B("leaf",Vector3f(0,0,0),(){
		// Dark glossy green with a lighter midrib.
		auto leaf=image(32,32,4);
		auto pixels=leaf.data;
		foreach(y;0..32) foreach(x;0..32){
			auto rib=max(0.0f,1-abs(x-15.5f)/2.5f);
			auto vein=0.08f*max(0.0f,1-abs(abs(x-15.5f)-abs(y%8-4)*1.5f-3)/1.5f);
			auto k=0.85f+0.25f*rib+vein+0.04f*sin(x*0.9f+y*0.5f);
			auto p=(y*32+x)*4;
			pixels[p]=cast(ubyte)min(255.0f,40*k); pixels[p+1]=cast(ubyte)min(255.0f,105*k+40*rib);
			pixels[p+2]=cast(ubyte)min(255.0f,38*k); pixels[p+3]=255;
		}
		return B.makeTexture(leaf,false);
	});
}

/// A thin round ring (a gold edge on a brim): a tube of `thickness` around an ellipse.
void addRing(B)(ref Saxs!B model,int bone,Vector3f centre,Vector3f up,Vector3f front,float width,float depth,float thickness,
	B.Texture texture,int segments=20){
	auto n=up.normalized,f=(front-n*dot(front,n)).normalized,s=cross(f,n).normalized;
	enum around=4;
	Vector3f[][] rings;
	foreach(j;0..around+1){ // rows run around the tube; each row runs around the ellipse
		auto b=cast(float)(2*PI*j/around);
		Vector3f[] ring;
		foreach(i;0..segments){
			auto a=cast(float)(2*PI*i/segments);
			auto radial=(s*(width*cos(a))+f*(depth*sin(a)));
			auto outward=radial.normalized;
			ring~=centre+radial+outward*(thickness*cos(b))+n*(thickness*sin(b));
		}
		rings~=ring;
	}
	addSurface!B(model,bone,rings,texture,1.0f);
}
