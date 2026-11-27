-- Hostile air-defence systems drawn as SIT threat rings.
-- p: {lower-case plain substring of the DCS unit type name, role}
--   ln    launcher without its own radar (ring centre)
--   telar launcher with its own radar (ring centre + emitter state)
--   ir    launcher with no radar (always drawn as active)
--   tr    separate radar (emitter state only; never a ring centre)
--   ewr   early-warning radar (label "S", no ring)
--   ship  ship with area air defence (ring centre + emitter state)
-- range: nominal maximum engagement range in metres (ring radius).
-- kind: sam / ship / ewr are shown by default; aaa and manpad are not.
-- To add or change systems without editing this file, create
-- Saved Games/DCS/Mods/tech/F15C_DL/threat_user.lua returning
--   {systems={ {code=..., range=..., kind=..., p={{'name part','ln'}}} }, options={aaa=true}}
-- (user systems are matched first).
return {
    options={sam=true,ship=true,ewr=true,aaa=false,manpad=false,max_rows=40},
    systems={
        {code=10,range=75000,kind='sam',p={{'s-300ps 5p85','ln'},{'s-300ps 40b6m','tr'},{'s-300ps 30h6','tr'},{'s-300ps 64h6e','tr'}}},
        {code=5,range=240000,kind='sam',p={{'s-200_launcher','ln'},{'rpc_5n62v','tr'}}},
        {code=2,range=43000,kind='sam',p={{'s_75m_volhov','ln'},{'hq_2_guideline_ln','ln'},{'snr_75v','tr'}}},
        {code=3,range=25000,kind='sam',p={{'5p73 s-125 ln','ln'},{'snr s-125 tr','tr'}}},
        {code=11,range=35000,kind='sam',p={{'sa-11 buk ln','telar'},{'sa-11 buk sr','tr'}}},
        {code=6,range=24000,kind='sam',p={{'kub 2p25 ln','ln'},{'kub 1s91 str','tr'}}},
        {code=15,range=12000,kind='sam',p={{'tor 9a331','telar'}}},
        {code=8,range=10300,kind='sam',p={{'osa 9a33','telar'}}},
        {code=19,range=8000,kind='sam',p={{'2s6 tunguska','telar'}}},
        {code=13,range=5000,kind='sam',p={{'strela-10','ir'}}},
        {code=9,range=4200,kind='sam',p={{'strela-1 9p31','ir'}}},
        {code=103,range=100000,kind='sam',p={{'patriot ln','ln'},{'patriot str','tr'}}},
        {code=102,range=40000,kind='sam',p={{'hawk ln','ln'},{'hawk tr','tr'},{'hawk sr','tr'},{'hawk cwar','tr'}}},
        {code=105,range=25000,kind='sam',p={{'nasams_ln','ln'},{'nasams_radar','tr'}}},
        {code=107,range=12000,kind='sam',p={{'hq-7_ln','ln'},{'hq-7_str','tr'}}},
        {code=104,range=8000,kind='sam',p={{'roland ads','telar'},{'roland radar','tr'}}},
        {code=106,range=6800,kind='sam',p={{'rapier_fsa_launcher','ln'},{'rapier_fsa_blindfire','tr'}}},
        {code=108,range=6000,kind='sam',p={{'m48 chaparral','ir'}}},
        {code=109,range=4500,kind='sam',p={{'m1097 avenger','ir'}}},
        {code=110,range=4500,kind='sam',p={{'m6 linebacker','ir'}}},
        {code=18,range=5200,kind='manpad',p={{'igla','ir'}}},
        {code=121,range=4500,kind='manpad',p={{'stinger','ir'}}},
        {code=111,range=4000,kind='aaa',p={{'gepard','telar'},{'zsu-23-4','telar'},{'vulcan','telar'},{'zu-23','ir'},{'zsu_57_2','ir'},{'s-60_type59','ir'},{'ks-19','ir'}}},
        {code=101,range=0,kind='ewr',p={{'1l13 ewr','ewr'},{'55g6 ewr','ewr'},{'fps-117','ewr'},{'rls_19j6','ewr'}}},
        {code=113,range=75000,kind='ship',p={{'moscow','ship'},{'piotr','ship'}}},
        {code=114,range=12000,kind='ship',p={{'neustrash','ship'},{'kuznecow','ship'},{'cv_1143_5','ship'}}},
        {code=112,range=10000,kind='ship',p={{'rezky','ship'},{'albatros','ship'}}},
        {code=116,range=100000,kind='ship',p={{'type_052c','ship'}}},
        {code=117,range=40000,kind='ship',p={{'type_054a','ship'}}},
        {code=115,range=30000,kind='ship',p={{'type_052b','ship'}}},
        {code=119,range=100000,kind='ship',p={{'ticonderog','ship'},{'uss_arleigh_burke','ship'}}},
        {code=118,range=40000,kind='ship',p={{'perry','ship'}}},
    },
}
