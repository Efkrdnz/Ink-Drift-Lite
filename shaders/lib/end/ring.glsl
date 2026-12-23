// The End. All marks, including the smallest stars, live on the celestial sphere.
vec3 idEndSeed(vec3 v) {
    v = fract(v * vec3(0.1397, 0.1271, 0.1619));
    v += dot(v, v.yzx + 27.37);
    return fract((v.xxy + v.yzz) * v.zyx);
}

float idEndWash(vec2 p) {
    vec2 cell = floor(p);
    vec2 uv = fract(p);
    uv = uv * uv * (3.0 - 2.0 * uv);
    vec4 h = fract(dot(cell, vec2(0.11931, 0.27317)) +
                   vec4(0.0, 0.11931, 0.27317, 0.39248));
    h *= h + 31.7;
    h = fract(h * (h + 7.6));
    return mix(mix(h.x, h.y, uv.x), mix(h.z, h.w, uv.x), uv.y) - 0.5;
}

// A pin of light appears only where the sphere grazes a star in 3D.
// Keep the full footprint inside its cell so there are no cube-face seams.
vec3 idEndStars(vec3 p, float pixel, float farLayer) {
    vec3 seed = idEndSeed(floor(p));
    vec3 delta = fract(p) - 0.5 - 0.38 * (seed - 0.5);
    float rarity = fract(dot(seed, vec3(31.9, 17.7, 5.3)));
    float size = mix(0.061, 0.118, rarity * rarity);
    float dist = length(delta);
    float core = 1.0 - smoothstep(size - pixel * 0.55, size + pixel * 0.55, dist);
    float glow = max(0.0, 1.0 - dist * 3.3);
    float light = core + 0.30 * glow * glow;
    if (rarity > 0.945 && farLayer < 0.5) {
        vec3 axes = abs(delta);
        float spike = min(max(axes.x, axes.z), max(axes.y, axes.z));
        light += glow * (1.0 - smoothstep(0.012, 0.040 + pixel * 0.48, spike));
    }
    vec3 tint = mix(vec3(0.46, 0.66, 1.0), vec3(1.0, 0.75, 0.95), seed.y);
    return tint * light * (0.22 + 0.68 * rarity) * (1.0 - 0.52 * farLayer);
}

// Distances in the object frame are in ring radii. Clip rays against
// pairs of planes. The entry plane supplies a geometric surface normal.
struct EndHit {
    float t;
    vec3 n;
    vec3 local;
    vec3 seed;
    float cover;
    float chip;
};
void endSlab(vec3 ro, vec3 rd, vec3 plane, float width,
             inout vec2 span, inout vec3 normal) {
    float slope = dot(rd, plane);
    float inv = (slope < 0.0 ? -1.0 : 1.0) / max(abs(slope), 1e-7);
    float t = -dot(ro, plane) * inv;
    float halfTime = width * abs(inv);
    if (t - halfTime > span.x) normal = -sign(inv) * plane;
    span = vec2(max(span.x, t - halfTime), min(span.y, t + halfTime));
}
mat2 endRoll(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c,s,-s,c);
}

// Each segment has its own tilt, broken ends and pair of bevels.
// Clip the candidates near the plane crossing, then resolve by distance.
// The plane is a broad phase only. It does not determine the silhouette.
void endStone(vec3 ro, vec3 rd, float index, float angle, float pixel,
              inout EndHit hit) {
    vec3 seed = idEndSeed(vec3(index,8.11,43.7));
    float crack = min(abs(index-4.0), min(abs(index-15.5), abs(index-21.0)+0.75));
    if (crack < 0.7) return;
    float ruin = 1.0 - smoothstep(0.6, 2.4, crack);
    vec2 radial = vec2(cos(angle),sin(angle));
    vec2 tangent = vec2(-radial.y,radial.x);
    vec3 p = vec3(dot(ro.xy,radial),dot(ro.xy,tangent),ro.z);
    vec3 d = vec3(dot(rd.xy,radial),dot(rd.xy,tangent),rd.z);
    p -= vec3(1.0 + (seed.y-0.5)*(0.057+0.18*ruin),
              (seed.z-0.5)*0.032, (seed.x-0.5)*(0.065+0.11*ruin));
    vec3 miss = p - d * dot(d,p);
    if (dot(miss,miss) > 0.053) return;

    mat2 bevel = endRoll((seed.z-0.52)*(0.45+0.92*ruin));
    p.xz = bevel * p.xz;
    d.xz = bevel * d.xz;
    vec3 halfSize = vec3(0.082+0.048*seed.x, 0.119+0.011*seed.y, 0.061+0.056*seed.z);
    halfSize *= 1.0 - ruin * vec3(0.32,0.40,0.17);
    vec2 interval = vec2(0.0, 10.0);
    vec3 n = vec3(0.0);
    endSlab(p,d,vec3(1,0,0),halfSize.x,interval,n);
    endSlab(p,d,vec3(0,0,1),halfSize.z,interval,n);
    endSlab(p,d,vec3((seed.x-0.5)*0.33,1,(seed.y-0.5)*0.44),halfSize.y,interval,n);
    if (interval.x > interval.y || interval.x >= hit.t) return;
    endSlab(p,d,vec3(1,0,1), (halfSize.x+halfSize.z)*0.77,interval,n);
    endSlab(p,d,vec3(1,0,-1), (halfSize.x+halfSize.z)*(0.81-0.09*seed.y),interval,n);
    endSlab(p,d,vec3(0,1,0.85), halfSize.y+halfSize.z*0.57,interval,n);
    endSlab(p,d,vec3(1,-0.84,0.16), halfSize.x+halfSize.y*(0.71-0.35*ruin),interval,n);
    endSlab(p,d,vec3(0.46,0.75,-1), halfSize.z+halfSize.x*0.68,interval,n);
    if (interval.x >= interval.y) return;

    vec3 v = (p+d*interval.x)/halfSize;
    n.xz = transpose(bevel) * n.xz;
    n.xy = radial*n.x + tangent*n.y;
    hit.n = normalize(n);
    hit.local = v;
    hit.seed = seed;
    hit.t = interval.x;
    hit.cover = smoothstep(0.0, pixel*hit.t*1.9, interval.y-interval.x);
    hit.chip = 0.0;
}

// Free shards tumble on inclined orbits. A chipped octahedron has eight
// planar faces, so a hit costs four slab tests after the sphere rejection.
void endShard(vec3 ro, vec3 rd, float index, float angle, float clock,
              float orbit, float pixel, inout EndHit hit) {
    vec3 seed = idEndSeed(vec3(index, 42.6+orbit*8.1, 11.9));
    float beat = clock*(2.0+floor(seed.x*4.0))+seed.y*6.2831853;
    float phi = angle + 0.032*sin(beat) + (seed.z-0.5)*0.089;
    vec2 axis = vec2(cos(phi),sin(phi));
    float radius = mix(0.76,1.24,orbit) + (seed.y-0.5)*0.31+0.034*cos(beat);
    float z = (seed.z-0.5)*0.15 + 0.046*sin(beat);
    vec3 p = ro - vec3(axis*radius,z);
    float size = 0.010 + 0.061*seed.x*seed.x*seed.x;
    vec3 miss = p - rd*dot(rd,p);
    if (dot(miss,miss) > size*size*1.10) return;
    mat2 spin = endRoll(beat+clock*1.4);
    mat2 lean = endRoll(beat+seed.z*5.0);
    vec3 d=rd;
    p.xy = spin*p.xy; d.xy = spin*d.xy;
    p.yz = lean*p.yz; d.yz = lean*d.yz;
    vec3 inv = vec3(1.0, 1.45+1.2*seed.y, 1.1+seed.z);
    p *= inv; d *= inv;
    vec2 span = vec2(0.0,10.0);
    vec3 n = vec3(0);
    endSlab(p,d,vec3(1,1,1),size,span,n);
    endSlab(p,d,vec3(-1,1,1),size,span,n);
    endSlab(p,d,vec3(1,-1,1),size,span,n);
    endSlab(p,d,vec3(1,1,-1),size,span,n);
    if (span.x>=span.y || span.x>=hit.t) return;
    n *= inv;
    n.yz = transpose(lean)*n.yz;
    n.xy = transpose(spin)*n.xy;
    hit.n = normalize(n);
    hit.local = (p+d*span.x)/size;
    hit.t = span.x;
    hit.seed = seed;
    hit.chip = 1.0;
    hit.cover = smoothstep(0.0, pixel*hit.t*1.3,span.y-span.x);
}

void endStream(vec3 ro,vec3 rd,float clock,float orbit,float pixel,inout EndHit hit) {
    mat2 plane = endRoll(mix(-0.18,0.135,orbit));
    ro.xz=plane*ro.xz; rd.xz=plane*rd.xz;
    if (rd.z >= -0.14) return;
    vec2 crossing=ro.xy-rd.xy*(ro.z/rd.z);
    float dist=length(crossing);
    if (abs(dist-mix(0.76,1.24,orbit))>0.22+0.20/abs(rd.z)) return;
    float phase=clock*mix(1.4,0.66666667,orbit);
    const float stepAngle=6.2831853/32.0;
    float first=floor((atan(crossing.y,crossing.x)-phase)/stepAngle+0.5);
    float saved=hit.t;
    for(int j=-3;j<=3;++j){
        float i=first+float(j);
        endShard(ro,rd,mod(i,32.0),i*stepAngle+phase,clock,orbit,pixel,hit);
    }
    if(hit.t<saved)hit.n.xz=transpose(plane)*hit.n.xz;
}

// Light the actual exposed faces. A narrow luminous seam lies on the
// stone, with reflected violet from the core and a cool distant key light.
vec3 endMaterial(EndHit hit,vec3 p,vec3 rd,vec3 light,float clock,float pixel) {
    vec3 n=hit.n;
    vec3 v=hit.local;
    vec3 seed=hit.seed;
    float facing=clamp(dot(n,-rd),0.0,1.0);
    float diffuse=dot(n,light);
    float cavity=dot(n,vec3(-normalize(p.xy),0.0));
    float pulse=0.74+0.24*sin(3.0*clock+4.0*p.x-2.0*p.y);
    vec3 key=vec3(0.43,0.52,0.97);
    vec3 bounce=vec3(0.61,0.16,0.89);
    vec3 stone=mix(vec3(0.040,0.020,0.093),vec3(0.112,0.063,0.182),seed.y);
    float lit=max(0.0,diffuse);
    float glint=max(0.0,dot(n,normalize(light-rd)));
    vec3 color=stone*(0.43+0.53*seed.x);
    color+=key*(0.31*lit+0.27*lit*lit+0.38*pow(glint,18.0));
    // A weaker rose light catches the cut ends on the near rim.
    float fill=max(0.0,dot(n,vec3(-0.76,-0.51,0.398)));
    color+=vec3(0.235,0.078,0.18)*fill*fill*(0.44+0.61*seed.z);
    color+=bounce*(0.065+0.65*max(0.0,cavity))*pulse;
    color+=vec3(0.49,0.24,0.66)*pow(1.0-facing,3.5);
    if(hit.chip>0.5){
        return color*0.90 + vec3(0.50,0.29,0.82)*max(0.0,1.0-abs(v.z)*10.0)*lit;
    }

    float grain=idEndWash(v.xy*5.3+v.z*1.4+seed.xy*23.0);
    float cut=idEndWash(v.yz*14.0+v.x*6.1+seed.xy*49.0);
    float strata=v.x+0.075*grain+0.032*cut;
    float band=abs(strata+0.40);
    float aa=clamp(pixel*hit.t*8.0,0.012,0.09);
    float inlay=(1.0-smoothstep(0.025,0.025+aa,band))*smoothstep(0.48,0.87,v.z);
    float line=abs(v.z+0.20+0.095*grain);
    float split=(1.0-smoothstep(0.051,0.051+aa,line))*smoothstep(0.51,0.91,-v.x);
    float frame=max(0.0,1.0-abs(v.y)*1.05);
    float notch=abs(v.y+0.14+seed.z*0.35+0.20*v.x+0.06*grain+0.065*cut);
    float crack=(1.0-smoothstep(0.0,aa+0.012,notch))*smoothstep(0.35,0.86,seed.y);
    // Hairline chips continue down the outer walls, breaking up the shadow.
    float fault=abs(v.z-0.23+0.34*v.y+0.33*grain+0.15*cut);
    float seam=(1.0-smoothstep(0.0,0.015+aa,fault))*smoothstep(0.62,0.99,v.x);
    color+=vec3(0.45,0.18,0.73)*(0.11+0.44*seed.z)*seam;
    color*=0.90+0.18*grain+0.14*cut;
    color*=mix(0.52,1.0,smoothstep(0.0,0.18,frame));
    color*=1.0-0.58*smoothstep(0.055,0.065+aa,band)*(1.0-smoothstep(0.09,0.14+aa,band));
    color+=vec3(0.51,0.21,0.74)*(0.12*grain+0.92)*exp2(-7.8*band)*pulse;
    color+=vec3(0.89,0.57,1.0)*pulse*(inlay+split+0.46*crack);
    return color;
}

vec3 endOrbit(vec3 sky, vec3 ray, float pixel) {
    // Anchor the orbit above the central island. Attenuating displacement
    // far from the island keeps the distant object in the sky over outer islands.
    vec3 shift=cameraPosition-vec3(0,80,0);
    shift*=0.00106/(1.0+dot(shift,shift)*0.00000235);
    vec3 axis=vec3(0.0,0.5299193,0.8480481);
    vec3 center=axis*2.38-shift;
    float reach=dot(ray,center);
    if(reach<=0.0 || dot(center,center)-reach*reach>2.48) return sky;
    // All phases are periodic across Iris's 3600 second time wrap.
    float clock=frameTimeCounter*(0.05235987756*float(RING_SPEED)*0.01);
    float tilt=0.935+0.058*sin(clock*0.4);
    float swing=0.34+0.063*sin(clock*0.6);
    vec3 north=vec3(0.0,axis.z,-axis.y);
    vec3 east=vec3(1,0,0);
    vec3 u=east*cos(swing)+north*sin(swing);
    vec3 across=north*cos(swing)-east*sin(swing);
    vec3 v=across*cos(tilt)+axis*sin(tilt);
    vec3 pole=across*sin(tilt)-axis*cos(tilt);
    mat3 basis=mat3(u,v,pole);
    vec3 ro=-center*basis,rd=ray*basis;
    if(rd.z>=-0.15) return sky;
    vec2 plane=ro.xy-rd.xy*(ro.z/rd.z);
    float radius=length(plane);
    float width=abs(radius-1.0);
    EndHit hit=EndHit(10.0,vec3(0),vec3(0),vec3(0),0.0,0.0);
    if (width<0.22+0.24/abs(rd.z)){
        const float stepAngle=6.2831853/26.0;
        float phase=clock+0.26;
        float next=floor((atan(plane.y,plane.x)-phase)/stepAngle+0.5);
        for(int j=-3;j<=3;++j){
            float i=next+float(j);
            endStone(ro,rd,mod(i,26.0),i*stepAngle+phase,pixel,hit);
        }
    }
    endStream(ro,rd,clock,0.0,pixel,hit);
    endStream(ro,rd,clock,1.0,pixel,hit);

    // Narrow penumbra behind the stones. The actual faces shadow the stars.
    sky*=0.68+0.32*smoothstep(0.20,1.08,radius);
    sky+=vec3(0.168,0.053,0.28)*exp2(-8.5*width);
    if(hit.t<9.0){
        vec3 light=normalize(vec3(0.62,0.69,-0.32)+vec3(0.15*sin(clock*0.6),0.0,0.17*cos(clock*0.8)))*basis;
        vec3 color=endMaterial(hit,ro+rd*hit.t,rd,light,clock,pixel);
        sky=mix(sky,color,hit.cover);
    }
    return sky;
}

vec3 endSky(vec3 ray) {
    float pixel = clamp(max(length(dFdx(ray)), length(dFdy(ray))), 0.00012, 0.004);
    vec3 center = vec3(0.0, 0.42261826, 0.90630779);
    vec3 up = vec3(0.0, center.z, -center.y);
    float front = dot(ray, center);
    vec2 screen = vec2(ray.x, dot(ray, up));
    vec2 axis = mat2(0.943, -0.333, 0.333, 0.943) * screen;

    // A torn ribbon of gas wraps around the sphere. Offset the projections
    // between scales so the filaments don't mirror at the poles.
    vec2 p = axis * vec2(2.4, 5.2) + vec2(1.3, 0.61) * front;
    float bend = idEndWash(p + 17.1);
    float folds = idEndWash(p.yx * 2.15 + vec2(bend, front));
    vec2 curl = p + vec2(0.55 * folds, bend + 0.34 * folds);
    float wisps = idEndWash(curl * 4.7);
    float dust = idEndWash(curl.yx * 10.2 + wisps * 0.4);
    float grain = idEndWash(p * 32.1);
    float ridge = axis.y + 0.21 * axis.x * axis.x - 0.05 + 0.29 * bend + 0.108 * folds;
    float drift = ridge + 0.047 * wisps + 0.017 * dust;
    float width = abs(drift);
    float haze = exp2(-4.1 * width);
    float veil = exp2(-12.0 * width);
    float depth = clamp(0.60 + 0.66 * folds + 0.55 * wisps + 0.29 * dust + 0.11 * grain, 0.0, 1.0);
    float fire = smoothstep(-0.76, 0.77, -axis.x + 0.46 * front + 0.36 * bend);
    vec3 ink = mix(vec3(0.080, 0.130, 0.43), vec3(0.44, 0.088, 0.46), fire);
    vec3 light = mix(vec3(0.25, 0.58, 0.91), vec3(0.97, 0.43, 0.69), fire);
    vec3 sky = vec3(0.026, 0.013, 0.067) + vec3(0.030, 0.010, 0.062) * (0.5 + bend);
    sky += ink * haze * (0.46 + 0.66 * depth);
    sky += light * veil * depth * depth * 0.68;
    float strand = abs(drift - 0.092 - 0.106 * folds - 0.015 * grain);
    sky += light * 0.19 * exp2(-55.0 * strand) * depth;
    sky *= 1.0 - 0.65 * exp2(-29.0 * abs(drift + 0.047 + 0.042 * wisps)) * (1.0 - depth);
    vec3 stars = idEndStars(ray * 73.0 + 19.7, pixel * 73.0, 1.0);
    stars += idEndStars(ray * 27.0 - 5.8, pixel * 27.0, 0.0);
    sky += (1.0 - sky) * stars;
    sky=endOrbit(sky,ray,pixel);
    return clamp(sky, 0.0, 1.0);
}
