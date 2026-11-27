"""Check the calibration pose chain under the init_rot convention derived from
the MiG-29S geometry (R = Rz(a1) Ry(a2) Rx(a3), degrees, right-handed matrices
in an x-right / y-up / z-forward frame) and DCS-like controller semantics."""
import json, math, sys
import numpy as np

def Rx(t): c,s=math.cos(t),math.sin(t); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def Ry(t): c,s=math.cos(t),math.sin(t); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def Rz(t): c,s=math.cos(t),math.sin(t); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def rot(r): return Rz(math.radians(r[0]))@Ry(math.radians(r[1]))@Rx(math.radians(r[2]))

E=json.load(open(sys.argv[1])); by={e['name']:e for e in E}
def chain_to_plane():
    out=[];n=by['F15DL_PLANE']
    while n: out.append(n); n=by.get(n.get('parent_element'))
    return out[::-1]

def pose(params):
    M=np.eye(4)
    for e in chain_to_plane():
        p=np.array(e.get('init_pos',[0,0,0])+[0]*(3-len(e.get('init_pos',[0,0,0]))),float)
        r=e.get('init_rot',[0,0,0]); r=list(r)+[0]*(3-len(r))
        R=rot(r); ctrl_R=np.eye(3)
        for c in e.get('controllers',[]):
            if c[0]=='set_origin_to_cockpit_shape': continue
            v=params.get(e['element_params'][c[1]],0)
            if c[0]=='move_left_right_using_parameter': p=p+np.array([v*c[2],0,0])
            elif c[0]=='move_up_down_using_parameter': p=p+np.array([0,v*c[2],0])
            elif c[0]=='rotate_using_parameter': ctrl_R=Rz(v*c[2])
        L=np.eye(4); L[:3,:3]=R@ctrl_R; L[:3,3]=p
        M=M@L
    return M

base=pose({})
geo=[e for e in chain_to_plane() if e['name']=='F15DL_ANCHOR'][0]
print('anchor pos',geo['init_pos'],'rot',geo['init_rot'])
ref=np.eye(4); ref[:3,:3]=rot(geo['init_rot']); ref[:3,3]=geo['init_pos']
print('zero offsets == base pose:',np.allclose(base,ref,atol=1e-12))
def local_delta(params):
    M=pose(params); D=np.linalg.inv(base)@M; return D
for name,params in [('dz +10mm',{'F15DL_CAL_DZ':0.01}),('dx +10mm',{'F15DL_CAL_DX':0.01}),('dy +10mm',{'F15DL_CAL_DY':0.01})]:
    D=local_delta(params); print(f'{name}: translation in screen frame {np.round(D[:3,3]*1000,3)} mm, rotation identity {np.allclose(D[:3,:3],np.eye(3))}')
for name,params,axis in [('pitch +5',{'F15DL_CAL_PITCH':5},'x'),('yaw +5',{'F15DL_CAL_YAW':5},'y'),('roll +5',{'F15DL_CAL_ROLL':5},'z')]:
    D=local_delta(params); R=D[:3,:3]
    ang=math.degrees(math.acos(max(-1,min(1,(np.trace(R)-1)/2))))
    w=np.array([R[2,1]-R[1,2],R[0,2]-R[2,0],R[1,0]-R[0,1]]); w=w/np.linalg.norm(w)
    print(f'{name}: rotation {ang:.2f} deg about screen axis {np.round(w,4)} (expected {axis}), translation {np.round(D[:3,3]*1000,4)} mm')
# where the screen centre ends up (cockpit frame) and where its normal points
c=base@np.array([0,0,0,1]); n=base[:3,:3]@np.array([0,0,-1])
print('screen centre in cockpit frame (m):',np.round(c[:3],4),' face normal (toward pilot):',np.round(n,3))
# Optional: compare the built screen with the PACS glass: the cockpit-model
# connectors MFD-PLASHKA-CENTER/UP/DOWN/RIGHT (scene JSON from
# tools/edm_nodes.py; model x fwd, y up, z right -> overlay (z, y, x)) plus the
# glass seen beyond them in the 0.9.7 cockpit screenshot: 4.7 mm left, 6.7 mm
# right, 2.8 mm above, none below. The page (its CAL frame) must match that
# glass; the black background must reach 8 mm beyond it on every side.
if len(sys.argv) > 2:
    S = json.load(open(sys.argv[2]))
    pts = {n['name']: n['matrix'] for n in S['nodes'] if n['name'].startswith('MFD-PLASHKA-')}
    def model(name):
        m = pts[name]; return np.array([m[2][3], m[1][3], m[0][3]])
    C, U, D, Rt = (model('MFD-PLASHKA-' + k) for k in ('CENTER', 'UP', 'DOWN', 'RIGHT'))
    mid = (U + D) / 2
    a = np.linalg.norm(Rt - C); b = np.linalg.norm(U - D) / 2
    r = (Rt - C) / a; u = (U - D) / (2 * b)
    LEFT, RIGHT, TOP, BOTTOM = 0.0047, 0.0067, 0.0028, 0.0
    G = mid + r * (RIGHT - LEFT) / 2 + u * (TOP - BOTTOM) / 2
    gw, gh = a + (LEFT + RIGHT) / 2, b + (TOP + BOTTOM) / 2
    frame = by['F15DL_CAL_FRAME']['vertices']
    hw = max(v[0] for v in frame) - 0.0003; hh = max(v[1] for v in frame) - 0.0003 # stroke 0.6 mm
    def world(x, y): return (base @ np.array([x, y, 0, 1]))[:3]
    checks = {'centre': (world(0, 0), G), 'top edge': (world(0, hh), G + u * gh), 'bottom edge': (world(0, -hh), G - u * gh),
              'right edge': (world(hw, 0), G + r * gw), 'left edge': (world(-hw, 0), G - r * gw),
              'connectors\' top': (world(-(RIGHT - LEFT) / 2, b - (TOP - BOTTOM) / 2), U),
              'connectors\' bottom': (world(-(RIGHT - LEFT) / 2, -b - (TOP - BOTTOM) / 2), D)}
    worst = 0
    for name, (got, want) in checks.items():
        err = np.linalg.norm(got - want) * 1000; worst = max(worst, err)
        print(f'{name}: overlay {np.round(got, 5)} glass {np.round(want, 5)} error {err:.3f} mm')
    bg = by['F15DL_BACKGROUND']['vertices']
    mx = min(max(v[0] for v in bg) - hw, max(v[1] for v in bg) - hh, -min(v[0] for v in bg) - hw, -min(v[1] for v in bg) - hh)
    print('page %.1f x %.1f mm (connectors %.1f x %.1f mm), background margin %.1f mm' % (2 * hw * 1000, 2 * hh * 1000, 2 * a * 1000, 2 * b * 1000, mx * 1000))
    ok = worst < 0.2 and abs(mx - 0.008) < 1e-6
    print(('PASS' if ok else 'FAIL') + f' page matches the PACS glass (worst {worst:.3f} mm), background 8 mm beyond it')
