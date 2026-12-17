import Foundation

// Self-contained Metal source. Only these shipping shaders are ever compiled.
// No downloadable programs or external shader files are required.
enum StudioLight {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct Vtx {
        float4 p;
        float4 n;
    };
    struct Object {
        float4x4 pose;
        float4 extent;
        float4 paint;
        float4 extras;
    };
    struct Light {
        float4x4 camera;
        float4x4 sun;
        float4 lamp;
        float4 eye;
        float4 mood;
    };
    struct Surface {
        float4 position [[position]];
        float3 local;
        float3 world;
        float3 normal;
        float4 paint [[flat]];
        float4 extras [[flat]];
        float3 shadow;
    };

    float3 worldPoint(Vtx v, Object o) {
        float r=o.extent.w;
        float3 p=v.p.xyz*(o.extent.xyz-r)+v.n.xyz*r;
        return (o.pose*float4(p,1)).xyz;
    }

    vertex float4 castShade(const device Vtx* mesh [[buffer(0)]],
                            const device Object* things [[buffer(1)]],
                            constant Light& light [[buffer(2)]],
                            uint vid [[vertex_id]],uint tile [[instance_id]]) {
        Object o=things[tile];
        // Water, ribbons of light and glowing glass do not cast solid shadows.
        if (o.paint.w==5 || o.paint.w==4 || o.paint.w==9 || o.paint.w==10 || o.paint.w==18) return float4(4,4,4,1);
        return light.sun*float4(worldPoint(mesh[vid],o),1);
    }

    vertex Surface sculpt(const device Vtx* mesh [[buffer(0)]],
                          const device Object* things [[buffer(1)]],
                          constant Light& light [[buffer(2)]],
                          uint vid [[vertex_id]],uint tile [[instance_id]]) {
        Vtx v=mesh[vid];
        Object o=things[tile];
        float3 p=worldPoint(v,o);
        float3 n=o.extras.x==0 ? v.n.xyz : v.n.xyz / max(o.extent.xyz,float3(0.0001));
        float3 normal=normalize((o.pose*float4(n,0)).xyz);
        float4 uv=light.sun*float4(p+normal*0.0065,1);
        Surface stage;
        stage.position=light.camera*float4(p,1);
        stage.local=v.p.xyz;
        stage.world=p;
        stage.normal=normal;
        stage.paint=o.paint;
        stage.extras=o.extras;
        stage.shadow=float3(uv.x*0.5+0.5,0.5-uv.y*0.5,uv.z-0.00027);
        return stage;
    }

    float softShadow(depth2d<float> atlas, float3 uv) {
        constexpr sampler shade(coord::normalized, filter::linear, address::clamp_to_edge, compare_func::less_equal);
        if (any(uv.xy<0.003) || any(uv.xy>0.997)) return 1;
        float2 step=float2(1.18/float(atlas.get_width()));
        float value=0;
        for(int i=-1;i<=1;i++) {
            for(int j=-1;j<=1;j++) {
                value+=atlas.sample_compare(shade,uv.xy+step*float2(i,j),uv.z);
            }
        }
        return value*(1.0/9.0);
    }

    float baseNoise(float2 p) {
        float3 v=fract(float3(p.x,p.y,p.x)*float3(.1031,.11369,.13787));
        v+=dot(v,v.yzx+19.19);
        return fract((v.x+v.y)*v.z);
    }

    float noise(float2 p) {
        float2 i=floor(p), f=fract(p);
        float2 q=f*f*(3.0-2.0*f);
        return mix(mix(baseNoise(i),baseNoise(i+float2(1,0)),q.x),
                   mix(baseNoise(i+float2(0,1)),baseNoise(i+1.0),q.x),q.y);
    }

    float3 tide(float3 p,float t,float3 tint,float visibility,float night){
        float2 r=p.xz;
        float2 uv=r*float2(1.1,2.4);
        float n=noise(uv+float2(t*0.20,-t*0.19));
        float crest=sin(r.y*8.5+sin(r.x*3.2+n*4+t*0.9)+n*4.7-t*1.2);
        float3 a=mix(tint*float3(0.46,0.79,0.924),tint*float3(1.31,1.07,1.03),n);
        a+=float3(.02,.032,.038)*crest;
        float ripple=smoothstep(0.86,0.97,crest)*smoothstep(0.74,0.88,n);
        float spark=smoothstep(0.84,0.96,noise(uv*float2(2.0,5.0)+float2(t*0.2,t*0.47)));
        a=mix(a,float3(0.92,1,1),min(ripple*0.83+spark*0.6,1.0));
        a*=mix(float3(0.43,0.65,0.82),float3(1),visibility);
        return mix(a,a*float3(.78,.53,.76),night);
    }

    float proximity(depth2d<float> room,constant Light& l,float3 p,float3 n) {
        constexpr sampler nearMap(coord::normalized, filter::nearest, address::clamp_to_edge);
        float2 size=l.mood.yz;
        float3 point=(l.camera*float4(p,1)).xyz;
        float2 loc=float2(point.x*0.5+0.5,0.5-point.y*0.5);
        float3 norm=(l.camera*float4(n,0)).xyz*float3(size.x*0.5,-size.y*0.5,-44);
        float radius=clamp(.046*size.x,.139,.405);
        float occ=0;
        float2 ray=float2(.707,.707);
        for (int j=0;j<15;j++) {
            ray=float2(-.73736888*ray.x-.67549029*ray.y,.67549029*ray.x-.73736888*ray.y);
            float2 offset=ray*(.05+float(j)*.049)*radius;
            float2 uv=loc+offset/size;
            float z=room.sample(nearMap,uv);
            float3 delta=float3(offset,(point.z-z)*44.0);
            float dist=max(.0001,length(delta));
            float angle=max(0.0,dot(norm,delta)-.006-dist*.095)/dist;
            occ+=angle*max(0.0,1.0-dist/radius);
        }
        return saturate(occ*.113);
    }

    fragment float4 finishClay(Surface f [[stage_in]],constant Light& light [[buffer(2)]],
                               depth2d<float> atlas [[texture(0)]],
                               depth2d<float> room [[texture(1)]]) {
        float3 L=light.lamp.xyz, E=light.eye.xyz, H=normalize(L+E);
        float3 N=normalize(f.normal);
        float3 P=f.world;
        float3 ink=f.paint.rgb;
        float kind=f.paint.w;
        float t=light.lamp.w;
        float night=light.mood.x;
        if(kind==18) {
            float gradient=smoothstep(-0.71,2.06,P.y);
            float3 morning=mix(float3(1,.928,.692),float3(.239,.767,.988),gradient);
            float3 evening=mix(float3(1,.539,.376),float3(.22,.132,.465),gradient);
            float warm=exp(-length(float2(P.x-1.17,P.y-.92))*1.64);
            float2 delta=P.xy-float2(1.157,1.083);
            float sunbeam=smoothstep(-.12,.22,sin(atan2(delta.y,delta.x)*16.0+t*.095));
            float mist=.5+.5*noise(P.xy*float2(1.7,3.6)+float2(0,t*.06));
            float rays=(.02+.08*warm)*sunbeam*mist;
            return float4(mix(morning,evening,night)+warm*float3(.46,.19,.07)+rays*float3(1,.97,.64),1);
        }
        float visible=softShadow(atlas,f.shadow);
        float diffuse=max(0.0,dot(N,L));
        float soft=max(0.0,dot(N,L)*0.80+0.20);
        float spec=0.09, exponent=32;
        float edge=1.0-saturate(dot(N,E));
        float rim=edge*edge*(0.18+0.82*saturate(N.y+0.28));
        if(kind==5) return float4(tide(P,t,ink,visible,night),1);
        if(kind==10) return float4(ink*(.90+.10*N.y),1);
        if(kind==17) {
            float2 pattern=sin((P.xz+P.y*float2(0,1))*18.43);
            float check=step(0.0,pattern.x)+step(0.0,pattern.y);
            ink=mix(ink,float3(1,.959,.836),.09+check*.445);
        }
        if(kind==4) return float4(mix(ink,float3(1,.94,.84),0.15*pow(1.0-edge,3.0)),1);
        if(kind==13) {
            // Colored fur grows into a soft scalloped bib and two blush patches.
            float3 u=f.local;
            float mask=smoothstep(-.20,.26,u.z);
            float x=abs(u.x), y=u.y;
            bool cat=f.extras.y>0.5;
            float collar=-.15+0.15*smoothstep(.17,.52,x)-.60*smoothstep(.62,1.10,x);
            if(cat) collar=.53-.84*pow(x,.68)-.27*smoothstep(.62,.96,x);
            float edge=.013*sin(x*52.0)+.008*cos(x*104.0);
            float bib=(1-smoothstep(collar-.05+edge,collar+.047+edge,y))*mask;
            float bridge=1-smoothstep(0.0,.79,length(float2(u.x*2.3,u.y-.19)));
            float3 warm=cat ? float3(.54,.345,.27) : float3(1,.90,.62);
            ink=mix(ink,warm,.375*bridge*mask);
            ink=mix(ink,cat ? float3(1,.90,.78) : float3(1,.915,.749),bib);
            float blush=length(float2((x-.63)*3.6,(y+.23)*5.45));
            ink=mix(ink,float3(1,.516,.422),.59*(1.0-smoothstep(.04,1.03,blush))*mask);
            float gr=baseNoise(floor((u.xy+u.zy*.29)*175.0));
            ink*=0.979+0.042*gr;
            ink+=mask*float3(.028,.061,.065)*smoothstep(.11,.99,y);
            spec=.028;
        } else if(kind==14) {
            float3 u=f.local;
            bool cat=f.extras.y>0.5;
            float inside=smoothstep(.47,.59,u.z);
            float heart=smoothstep(.566+.085*cos(25.0*u.y)*smoothstep(.16,.42,abs(u.x)),.735,u.z);
            float3 border=cat ? float3(.56,.315,.29) : float3(1,.897,.72);
            float3 pink=mix(float3(.88,.38,.33),float3(1,.63,.50),u.y*.65+.45);
            ink=mix(ink,mix(border,pink,heart),inside);
            spec=.045;
        } else if(kind==15) {
            ink=mix(ink,float3(.51,.255,.115),.83*(1-smoothstep(-.8,-.18,f.local.y)));
            spec=.22;
            exponent=60;
        } else if(kind==16) {
            float3 u=f.local;
            float line=-.065+.62*(1.0-smoothstep(.32,.55,abs(u.x)))*smoothstep(.18,.50,u.z)+.12*smoothstep(.6,.9,-u.z);
            float height=u.y-line;
            float3 milk=float3(1,.951,.86);
            ink=mix(ink,milk,smoothstep(-.006,.006,height));
            ink=mix(ink,ink*.67,.68*(1.0-smoothstep(.0,.082,abs(height+.026))));
            ink*=.977+.046*baseNoise(floor((u.xy+u.zy*.24)*119.0));
            spec=.036;
        } else if(kind==1) {
            float2 grain=float2(P.x+0.47*P.z, P.z*7.5+P.y*11.0);
            float knots=noise(grain*.7);
            float line=sin(9.0*grain.y+knots*12.5+sin(grain.x*5.1))*0.5+0.5;
            ink*=0.925+0.106*knots+0.049*line;
            spec=0.067;
            exponent=18;
        } else if(kind==2) {
            spec=0.32;
            exponent=65;
        } else if(kind==3) {
            spec=0.62;
            exponent=46;
            ink*=0.90+0.11*smoothstep(-0.18,0.13,N.y)+0.08*cos(7.0*N.y);
        } else if(kind==6 || kind==12) {
            float gr=baseNoise(floor((f.local.xy+f.local.zy*0.27)*145.0));
            ink*=0.967+0.064*gr;
            spec=0.04;
            exponent=12;
        } else if(kind==7 || kind==11) {
            float stain=noise(float2(P.x+P.y,P.z+P.y)*5.8);
            ink*=0.956+0.066*stain;
            if (kind==7 && f.extras.y>0.5 && N.y>.76) {
                // A pressed border and four joined corner tiles. Keep the
                // centre quiet so route marks, food and chefs read at a glance.
                float2 q=abs(P.xz-round(P.xz));
                float2 v=.5-q;
                float joint=v.x+v.y;
                float rimDist=min(v.x,v.y);
                float inset=1-smoothstep(.009,.021,abs(rimDist-.065));
                float die=1-smoothstep(.104,.133,joint);
                float halo=1-smoothstep(.013,.027,abs(joint-.157));
                float motif=f.extras.y;
                float3 glaze=motif<1.5 ? float3(.85,.45,.20) :
                            motif<2.5 ? float3(.83,.30,.28) :
                            motif<4.5 ? float3(.49,.35,.52) : float3(.68,.34,.24);
                ink=mix(ink,glaze,.43*die+.074*inset+.154*halo);
                ink+=float3(.04,.045,.033)*(1-smoothstep(.048,.072,v.x))*
                     smoothstep(.018,.036,v.x);
            }
            spec=kind==7 ? 0.10 : 0.04;
        } else if(kind==8) {
            spec=0.11;
            ink=mix(ink,ink*float3(1.09,1.10,.82),smoothstep(-1.0,1.0,f.local.y));
        } else if(kind==9) {
            return float4(ink,1);
        }

        float lighting=soft*visible;
        float3 floorTint=float3(0.691,0.486,0.449);
        float3 skyTint=mix(float3(.831,.781,.814),float3(.694,.695,.842),night);
        float3 ambient=mix(floorTint,skyTint,saturate(N.y*0.65+0.43));
        float3 sun=mix(float3(.405,.395,.321),float3(.525,.413,.264),night);
        float occlusion=proximity(room,light,P,N);
        float3 shading=ambient+lighting*sun;
        shading+=max(0.0,N.z)*float3(.081,.081,.082);
        float3 fill=ink*shading;
        if(kind==3) fill+=float3(.153,.117,.046)*pow(saturate(dot(N,normalize(float3(-.74,.64,.23)))),4.23);
        float sheen=pow(max(0.0,dot(N,H)),exponent)*visible*diffuse;
        float3 reflections=spec*sheen*float3(1.0,.97,.89);
        float3 fresnel=pow(edge,3.0)*float3(.12,.095,.077)*max(0.10,N.y);
        float3 back=pow(saturate(dot(N,normalize(float3(.33,.72,-.76)))),5.0)*float3(.16,.135,.09);
        float contact=1.0-0.16*exp(-max(P.y,0.0)*11.0)*(1.0-abs(N.y));
        float3 tone=fill*contact+reflections+fresnel+back;
        tone*=1.0-occlusion*float3(.93,1.16,1.10);
        if(kind==6 || kind==13 || kind==14) tone+=rim*float3(.13,.099,.08);
        tone*=1.0-0.083*pow(edge,5.0);
        float peak=max(max(tone.r,tone.g),tone.b);
        if(peak>0.93) tone*= (0.93+0.07*(1.0-exp(-14.28*(peak-0.93))))/peak;
        float fog=smoothstep(2.56,7.93,-P.z)*light.mood.w;
        float3 horizon=mix(float3(.891,.977,.945),float3(.633,.455,.677),night);
        tone=mix(tone,horizon,fog*.708);
        return float4(saturate(tone),1);
    }
    """
}
