// Christmas hats and costumes for the original wizard models (local theme only).
//
// Every placement is in the local space of the bone that carries the piece (as
// the model's own vertices are), measured on the original models, so it
// follows all existing animations. Each wizard is only dressed when its model
// has the original bone and part counts: replacement models are left alone.
module xmas.hats;

import saxs : Saxs, BodyPart, Position, Vertex;
import dlib.math : Vector2f, Vector3f, dot;
import std.math : abs, cos, sin, PI;
import std.algorithm : canFind;
import nttData : WizardTag;
import xmas.costume;

/// Dresses an original wizard model. Returns false for other models.
bool dressWizard(B)(char[4] tag,char[4] model,ref Saxs!B saxs){
	auto first=saxs.bodyParts.length;
	bool original(string name,size_t bones,size_t parts){
		return model[]==name&&saxs.bones.length==bones&&saxs.bodyParts.length==parts;
	}
	if(tag==WizardTag.mithras&&original("egas",30,9)) mithras!B(saxs);
	else if(tag==WizardTag.ambassadorButa&&original("atub",30,9)) buta!B(saxs);
	else if(tag==WizardTag.abraxus&&original("XRBA",28,7)) abraxus!B(saxs);
	else if(tag==WizardTag.acheron&&original("liuq",32,9)) acheron!B(saxs);
	else if(tag==WizardTag.grakkus&&original("lgir",28,8)) grakkus!B(saxs);
	else if(tag==WizardTag.jadugarr&&original("rwnj",32,11)) jadugarr!B(saxs);
	else if(tag==WizardTag.marduk&&original("kdrm",32,9)) marduk!B(saxs);
	else if(tag==WizardTag.seerix&&original("xres",32,8)) seerix!B(saxs);
	else if(tag==WizardTag.shakti&&original("tkhs",32,11)) shakti!B(saxs);
	else if(tag==WizardTag.theRagman&&original("ziwx",28,8)) ragman!B(saxs);
	else if(tag==WizardTag.yogo&&original("OGOY",30,10)) yogo!B(saxs);
	else if(tag==WizardTag.hachimen&&original("dorb",26,12)) hachimen!B(saxs);
	else if(tag==WizardTag.charlotte&&original("rdps",25,8)) oldPlace!B(saxs,23,Vector3f(0,-0.10f,0.18f),1.0f);
	else if(tag==WizardTag.eldred&&original("oreh",32,7)) oldPlace!B(saxs,11,Vector3f(0,0.05f,0.13f),0.8f);
	else if(tag==WizardTag.sorcha&&original("terg",32,9)) sorcha!B(saxs);
	else return false;
	mergeParts!B(saxs,first); // one body part (draw call) per colour
	return true;
}

private:

/// A hat frame inside a bone: side, front and up in bone-local coordinates
/// (measured from the idle pose), so placements read as (side, front, up).
struct Frame{
	Vector3f s,f,u;
	Vector3f at(float side,float front,float up){ return s*side+f*front+u*up; }
}

void mithras(B)(ref Saxs!B m){
	// The head sits low in a hood that belongs to the torso (bone 2) and nods
	// inside it, so the hat is pulled over the hood.
	SantaHat hat={bone:2,base:Vector3f(0,0.05f,0.535f),up:Vector3f(0,-0.2f,1),width:0.25f,depth:0.21f,length:0.5f,
		fall:Vector3f(1,-0.6f,0),flop:0.7f,band:0.095f,pompom:0.075f,folds:0.06f,fullness:0.2f,slump:0.15f};
	addSantaHat!B(m,hat);
}

void abraxus(B)(ref Saxs!B m){
	// Soft, falls to the side; the band sits above her eyes.
	auto F=Frame(Vector3f(0.984f,-0.014f,0.178f),Vector3f(0.016f,1,-0.012f),Vector3f(-0.178f,0.015f,0.984f));
	SantaHat hat={bone:21,base:F.at(0.015f,-0.025f,0.135f),up:F.u,front:F.f,width:0.118f,depth:0.155f,length:0.36f,
		fall:F.s,flop:0.62f,band:0.065f,pompom:0.05f,folds:0.05f,fullness:0.12f};
	addSantaHat!B(m,hat);
}

void acheron(B)(ref Saxs!B m){
	// Behind the spike that rises from his forehead.
	auto F=Frame(Vector3f(1,0,0),Vector3f(0,1,0),Vector3f(0,0,1));
	SantaHat hat={bone:14,base:F.at(0,-0.03f,0.08f),up:F.u-F.f*0.35f,front:F.f,width:0.085f,depth:0.095f,length:0.34f,
		fall:F.s-F.f*0.5f,flop:0.62f,band:0.06f,pompom:0.045f,folds:0.05f,fullness:0.1f};
	addSantaHat!B(m,hat);
}

void grakkus(B)(ref Saxs!B m){
	// His head (bone 7) is a tall cone between two big horns of the torso
	// (bone 5): all three turn red, with a fur band over the edge of the red
	// and a pompom on each tip, both fitted to the recoloured geometry.
	auto F=Frame(Vector3f(0.987f,-0.065f,0.149f),Vector3f(-0.157f,-0.148f,0.976f),Vector3f(-0.041f,-0.987f,-0.156f));
	auto T=Frame(Vector3f(1,-0.003f,-0.008f),Vector3f(0.006f,-0.373f,0.928f),Vector3f(-0.006f,-0.928f,-0.373f));
	auto axis=F.at(-0.03f,-0.41f,0.91f).normalized;
	auto fu=F.u,tu=T.u;
	// Direction of each shoulder horn between its middle and upper part.
	Vector3f[2] hornAxes=[(Vector3f(-0.286f,-0.638f,-0.363f)-Vector3f(-0.289f,-0.538f,-0.328f)).normalized,
		(Vector3f(0.302f,-0.641f,-0.354f)-Vector3f(0.279f,-0.547f,-0.351f)).normalized];
	auto parts=m.bodyParts.length;
	Recolored[] cone,left,right;
	foreach(part;0..parts){
		cone~=recolor!B(m,cast(int)part,7,everyCorner((Vector3f p,int b)=>b==7&&dot(p,fu)>0.25f));
		left~=recolor!B(m,cast(int)part,5,everyCorner((Vector3f p,int b)=>b==5&&dot(p,tu)>0.52f&&p.x< -0.12f));
		right~=recolor!B(m,cast(int)part,5,everyCorner((Vector3f p,int b)=>b==5&&dot(p,tu)>0.52f&&p.x>0.12f));
	}
	bandAndPompom!B(m,7,merge(cone),axis,F.f,0.05f);
	foreach(k,side;[merge(left),merge(right)])
		bandAndPompom!B(m,5,side,hornAxes[k],T.f,0.042f,Vector3f(1,1,1),T.u); // hooked tips: highest point is the tip
}

void jadugarr(B)(ref Saxs!B m){
	// His long head (bone 15); the horn on its back (bone 16) goes through the hat.
	auto F=Frame(Vector3f(0.998f,-0.061f,-0.007f),Vector3f(0.061f,0.998f,-0.017f),Vector3f(0.008f,0.017f,1));
	SantaHat hat={bone:15,base:F.at(0,-0.04f,0.2f),up:F.u,front:F.f,width:0.15f,depth:0.145f,length:0.52f,
		fall:-F.f+F.s*0.4f,flop:0.7f,band:0.075f,pompom:0.065f,folds:0.05f,fullness:0.12f};
	addSantaHat!B(m,hat);
}

void marduk(B)(ref Saxs!B m){
	auto F=Frame(Vector3f(0.999f,-0.035f,0),Vector3f(0.035f,0.997f,0.07f),Vector3f(-0.002f,-0.07f,0.998f));
	SantaHat hat={bone:21,base:F.at(0.01f,0.2f,0.1f),up:F.u+F.f*0.15f,front:F.f,width:0.17f,depth:0.23f,length:0.44f,
		fall:F.s,flop:0.62f,band:0.075f,pompom:0.06f,folds:0.05f,fullness:0.12f};
	addSantaHat!B(m,hat);
}

void seerix(B)(ref Saxs!B m){
	// Over her whole cobra hood; her crest stays inside (checked from 16 directions).
	auto F=Frame(Vector3f(1,-0.009f,0.011f),Vector3f(0.009f,1,0.018f),Vector3f(-0.011f,-0.018f,1));
	SantaHat hat={bone:13,base:F.at(0,0.075f,0.15f),up:F.u-F.f*0.03f,front:F.f,width:0.22f,depth:0.185f,length:0.5f,
		fall:F.s-F.f*0.6f,flop:0.7f,band:0.09f,pompom:0.07f,folds:0.06f,fullness:0.2f,slump:0.15f};
	addSantaHat!B(m,hat);
}

void shakti(B)(ref Saxs!B m){
	// Pulled over her horn, which stands straight and hooks back at the tip:
	// the band sits a bit back and the hat leans back over the hook before it
	// flops (no horn shows from 16 directions).
	auto F=Frame(Vector3f(0.998f,0,-0.07f),Vector3f(0.002f,0.999f,0.035f),Vector3f(0.07f,-0.035f,0.997f));
	SantaHat hat={bone:4,base:F.at(-0.006f,0.04f,0.155f),up:F.u-F.f*0.2f,front:F.f,width:0.12f,depth:0.14f,length:0.66f,
		fall:F.s*0.6f-F.f,flop:0.6f,bendStart:0.45f,band:0.065f,pompom:0.05f,folds:0.04f,fullness:0.3f};
	addSantaHat!B(m,hat);
}

void ragman(B)(ref Saxs!B m){
	// His whole top hat (part 2 above the brim, u>0.085) turns red, with a
	// white fur band, a thin gold ring on the brim and a sprig of holly.
	auto F=Frame(Vector3f(0.987f,-0.065f,0.149f),Vector3f(-0.157f,-0.148f,0.976f),Vector3f(-0.041f,-0.987f,-0.156f));
	auto u=F.u;
	recolor!B(m,2,7,everyCorner((Vector3f p,int b)=>b==7&&dot(p,u)>0.085f));
	auto bandBase=F.at(0.01f,0.05f,0.14f);
	addFurBand!B(m,7,bandBase,F.u,F.f,0.1f,0.128f,0.075f);
	addRing!B(m,7,F.at(0.004f,0.042f,0.1f),F.u,F.f,0.178f,0.178f,0.007f,furTexture!B(Vector3f(1.0f,0.78f,0.3f)));
	auto dir=(F.s*0.8f+F.f*0.6f).normalized; // front side, on his right
	auto onBand=bandBase+F.u*0.04f+F.s*(dot(dir,F.s)*0.11f)+F.f*(dot(dir,F.f)*0.142f);
	addHolly!B(m,7,onBand,dir,F.u,0.105f);
}

void yogo(B)(ref Saxs!B m){
	// His own tall pointed hat (part 2, bending on bones 14-16) turns red, with
	// a fur band at its rim and a pompom on its tip (bone 16).
	auto F=Frame(Vector3f(1,-0.001f,0.006f),Vector3f(0,0.982f,0.191f),Vector3f(-0.006f,-0.191f,0.982f));
	auto u=F.u;
	recolor!B(m,2,13,everyCorner((Vector3f p,int b)=>dot(p,u)>0.17f));
	addFurBand!B(m,13,F.at(0.01f,0.1f,0.12f),F.u-F.f*0.25f,F.f,0.145f,0.17f,0.075f);
	addPompom!B(m,16,moveToBone!B(m,Vector3f(0.008f,-0.057f,1.033f),13,16),Vector3f(0,0,1),0.065f);
}

void hachimen(B)(ref Saxs!B m){
	// Two dwarves: Santa on the -x one (bones 1-12, head 7, torso 2) and an elf
	// on the +x one (bones 13-25, head 15, torso 14).
	auto F=Frame(Vector3f(1,0,0),Vector3f(0,1,0),Vector3f(0,0,1));
	auto white=Vector3f(1,1,1),red=Vector3f(0.95f,0.2f,0.18f),gold=Vector3f(1.0f,0.82f,0.25f);
	auto black=Vector3f(0.13f,0.11f,0.1f),brown=Vector3f(0.42f,0.25f,0.12f),green=Vector3f(0.1f,0.5f,0.16f);
	// Coat and tunic: shoulder pads reach up around the neck and share faces
	// with the head bones, so a face counts when it touches the torso or a
	// shoulder and lies below the top of the collar.
	FaceTest coat(int[] body,int[] head){
		return (Vector3f[3] p,int[3] b){
			bool touches=false;
			foreach(k;0..3){
				if(!body.canFind(b[k])&&!head.canFind(b[k])) return false;
				if(body.canFind(b[k])) touches=true;
				if(!body.canFind(b[k])&&p[k].z>0.58f) return false;
			}
			return touches;
		};
	}
	auto santa=clothTexture!B(),elf=clothTexture!B(green);
	auto stripes=stripeTexture!B(red,Vector3f(0.95f,0.95f,0.92f));
	recolor!B(m,0,2,coat([2,3,5],[7,8]),santa);
	recolor!B(m,1,14,coat([14,17,19],[15,16]),elf);
	// Sleeves down to the bracers; the hands (and the crystal and the sword) stay.
	auto arm4=Vector3f(0.46f,0.74f,-0.5f).normalized,arm6=Vector3f(-0.47f,0.75f,-0.46f).normalized;
	auto arm18=Vector3f(-0.54f,0.68f,-0.5f).normalized,arm20=Vector3f(0.54f,0.38f,-0.76f).normalized;
	recolor!B(m,4,4,everyCorner((Vector3f p,int b)=>b==3||(b==4&&dot(p,arm4)<0.17f)),santa);
	recolor!B(m,3,6,everyCorner((Vector3f p,int b)=>b==5||(b==6&&dot(p,arm6)<0.2f)),santa);
	recolor!B(m,5,18,everyCorner((Vector3f p,int b)=>b==17||(b==18&&dot(p,arm18)<0.2f)),stripes);
	recolor!B(m,6,20,everyCorner((Vector3f p,int b)=>b==19||(b==20&&dot(p,arm20)<0.24f)),stripes);
	// Collar, hem, belt, buckle and buttons on each torso.
	void trims(int torso,Vector3f trim,Vector3f belt,Vector3f buttons,float buttonSize){
		addFurBand!B(m,torso,Vector3f(0,-0.01f,0.39f),F.u,F.f,0.19f,0.155f,0.07f,trim);
		addFurBand!B(m,torso,Vector3f(0.005f,0.037f,-0.085f),F.u,F.f,0.215f,0.16f,0.075f,trim);
		addFurBand!B(m,torso,Vector3f(0.005f,0.042f,0.03f),F.u,F.f,0.245f,0.225f,0.05f,belt);
		addFurBand!B(m,torso,Vector3f(0.005f,0.262f,0.055f),F.f,F.u,0.055f,0.04f,0.022f,gold);
		foreach(button;[Vector3f(0,0.262f,0.13f),Vector3f(0,0.248f,0.22f),Vector3f(0,0.19f,0.31f)])
			addPompom!B(m,torso,button,F.f,buttonSize,buttons);
	}
	trims(2,white,black,black,0.026f);
	trims(14,red,brown,gold,0.03f);
	// Cuffs at the end of the sleeves.
	addFurBand!B(m,4,Vector3f(0.07f,0.08f,-0.1f),arm4,F.u,0.095f,0.095f,0.06f,white);
	addFurBand!B(m,6,Vector3f(-0.065f,0.11f,-0.1f),arm6,F.u,0.105f,0.105f,0.06f,white);
	addFurBand!B(m,18,Vector3f(-0.07f,0.115f,-0.095f),arm18,F.u,0.1f,0.1f,0.06f,red);
	addFurBand!B(m,20,Vector3f(0.12f,0.1f,-0.12f),arm20,F.u,0.1f,0.1f,0.06f,red);
	// Hats: a Santa hat and a green elf hat with a golden bell-like pompom.
	SantaHat santaHat={bone:7,base:F.at(0,0.035f,0.19f),up:F.u-F.s*0.12f,front:F.f,width:0.125f,depth:0.145f,length:0.42f,
		fall:-F.s,flop:0.62f,band:0.07f,pompom:0.055f,folds:0.05f,fullness:0.12f};
	SantaHat elfHat={bone:15,base:F.at(0,0.035f,0.19f),up:F.u+F.s*0.12f,front:F.f,width:0.118f,depth:0.138f,length:0.5f,
		fall:F.s,flop:0.45f,bendStart:0.2f,band:0.07f,pompom:0.055f,folds:0.05f,
		cloth:green,trim:red,bobble:gold};
	addSantaHat!B(m,santaHat);
	addSantaHat!B(m,elfHat);
}

/// Charlotte and Eldred: the new hat exactly where the old one sat (band
/// centre `base`, radii 0.16 and 0.19 times `scale`, local z up).
SantaHat oldPlaceHat(int bone,Vector3f base,float scale){
	SantaHat hat={bone:bone,base:base-Vector3f(0,0,0.01f*scale),up:Vector3f(0,0,1),front:Vector3f(0,1,0),
		width:0.16f*scale,depth:0.19f*scale,length:0.42f*scale,fall:Vector3f(1,0,0),flop:0.62f,
		band:0.075f*scale,pompom:0.06f*scale,folds:0.05f,fullness:0.12f};
	return hat;
}

void oldPlace(B)(ref Saxs!B m,int bone,Vector3f base,float scale){
	addSantaHat!B(m,oldPlaceHat(bone,base,scale));
}

void sorcha(B)(ref Saxs!B m){
	// Where her old hat sat, with holly on the front-left of the band (her face
	// looks along local (-0.82,0.32)). Her fur trims are added afterwards.
	enum scale=0.78f;
	auto hat=oldPlaceHat(13,Vector3f(0,0.01f,0.18f),scale);
	addSantaHat!B(m,hat);
	auto dir=Vector3f(-0.5f,0.86f,0).normalized;
	auto onBand=hat.base+Vector3f(0,0,0.045f*scale)+Vector3f(dir.x*hat.width*1.1f,dir.y*hat.depth*1.1f,0);
	addHolly!B(m,13,onBand,dir,Vector3f(0,0,1),0.075f);
}

void buta(B)(ref Saxs!B m){
	// A big Santa hat that falls to his shoulder, where his old hat sat (bone 14),
	// and a white beard. He wears both in the Santa Buta costume and on the sleigh.
	enum scale=1.15f;
	auto hat=oldPlaceHat(14,Vector3f(0,0.08f,0.09f),scale);
	hat.width*=1.12f; hat.depth*=1.1f; hat.length=0.55f*scale; hat.flop=0.78f; hat.fullness=0.2f; hat.slump=0.15f;
	hat.pompom=0.07f*scale;
	addSantaHat!B(m,hat);
	butaBeard!B(m);
}

void butaBeard(B)(ref Saxs!B model){
	// Overlapping tapered locks add depth and follow the animated head bone.
	import dlib.image : image;
	enum locks=9, rings=5, segments=6, headBone=14;
	auto hair=image(64,64,4);
	auto pixels=hair.data;
	foreach(y;0..64) foreach(x;0..64){
		auto fiber=cast(int)(13.0f*sin(x*0.72f+3.0f*sin(y*0.08f)));
		auto noise=cast(int)((x*19+y*11+(x*y)%17)%13);
		auto shade=cast(ubyte)(221+fiber+noise);
		auto p=(y*64+x)*4;
		pixels[p]=shade; pixels[p+1]=shade; pixels[p+2]=cast(ubyte)(shade-5); pixels[p+3]=255;
	}
	BodyPart!B part;
	part.texture=B.makeTexture(hair,false);
	foreach(lock;0..locks){
		auto t=2.0f*lock/(locks-1)-1.0f;
		auto cheek=1.0f-t*t;
		auto length=0.18f+0.14f*cheek;
		auto first=cast(uint)part.vertices.length;
		foreach(row;0..rings+1){
			auto v=cast(float)row/rings;
			auto radiusX=0.052f*(1.0f-0.75f*v);
			auto radiusY=0.075f*(1.0f-0.55f*v);
			foreach(segment;0..segments+1){
				auto angle=cast(float)(2.0*PI*segment/segments);
				auto c=cos(angle),s=sin(angle);
				auto offset=Vector3f(0.20f*t*(1.0f-0.28f*v)+radiusX*c,
					0.28f+0.07f*cheek+0.09f*v+radiusY*s,
					-0.10f-0.03f*abs(t)-length*v);
				auto normal=Vector3f(c,s,-0.2f).normalized();
				auto index=cast(int)model.positions.length;
				model.positions~=Position(headBone,offset,1.0f,normal);
				part.vertices~=Vertex([index],Vector2f(cast(float)segment/segments,v));
			}
		}
		foreach(row;0..rings) foreach(segment;0..segments){
			auto a=first+cast(uint)(row*(segments+1)+segment), b=a+1;
			auto c=a+segments+1, d=c+1;
			part.faces~=[a,c,b];
			part.faces~=[b,c,d];
		}
	}
	model.bodyParts~=part;
}
