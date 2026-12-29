-- CIA RC4 | 19 positions relevees par Donutake en jeu avec F12.
-- z = SOL + 0.500 (garde au sol constante pour la creation).
-- Le repere de retrait et la creation utilisent le meme XYZ. Aucun decalage XY.
-- Points 07, 13 et 19 conserves mais exclus par le service RC3 (interieurs).
-- heading : radians; survey_z : altitude du personnage lors du releve.
-- Les types A/AT acceptent helicos, avions et jets selon la classification fournie.
local function pad(n,kind,x,y,survey_z,heading,ground,normal,interior)
 local air=kind=="A" or kind=="AT"
 -- HT : véhicules terrestres et hélicoptère, sans avion. Points choisis pour les
 -- avions : p01, p06, p14 et p16.
 local heli=air or kind=="HT"
 return {id=string.format("p%02d",n),name=string.format("Point %02d",n),category=kind,
  x=x,y=y,z=ground+0.5,survey_z=survey_z,ground=ground,normal=normal,heading=heading,interior=interior,
  ground_vehicle=kind=="T" or kind=="AT" or kind=="HT",heli=heli,plane=air,jet=air}
end
-- Delivery zone: other places around a point, surveyed in game. Same rules as pad.
-- Drawn zones: the corners walked around the free area of a point.
-- Single points surveyed without a direction: {point, x, y, ground}.
local function with_places(list,places,zones,points)
 for _,q in ipairs(points) do
  for _,s in ipairs(list) do
   if s.id==q[1] then s.points=s.points or {};s.points[#s.points+1]={x=q[2],y=q[3],ground=q[4]} end
  end
 end
 for id,corners in pairs(zones) do
  for _,s in ipairs(list) do
   if s.id==id and #corners>=3 then
    s.corners={};s.corner_low,s.corner_high=math.huge,-math.huge
    for _,c in ipairs(corners) do
     s.corners[#s.corners+1]={x=c[1],y=c[2]}
     s.corner_low,s.corner_high=math.min(s.corner_low,c[3]),math.max(s.corner_high,c[3])
    end
   end
  end
 end
 for _,q in ipairs(places) do
  for _,s in ipairs(list) do
   if s.id==q[1] then
    s.places=s.places or {}
    s.places[#s.places+1]={x=q[2],y=q[3],z=q[6]+0.5,survey_z=q[4],heading=q[5],ground=q[6]}
   end
  end
 end
 return list
end
return with_places({
 pad(1, "A", -2780.842,-4197.081,2.258,3.268666,1.316,1.000,0),
 pad(2, "T", -2799.007,-4271.874,2.229,4.414494,1.287,1.000,0),
 pad(3, "T", -2570.161,-4579.986,2.546,6.064121,1.604,1.000,0),
 pad(4, "T", -2992.163,-4158.320,1.963,3.485551,1.020,0.991,0),
 pad(5, "T", -3424.875,-6731.995,1.918,3.447476,0.976,0.999,0),
 pad(6, "A", -5936.390,-2306.604,2.502,3.935314,1.560,1.000,0),
 pad(7, "T", -5899.733,-2425.777,2.571,5.035187,1.629,1.000,171521),
 pad(8, "T", -2798.888,-3145.657,8.696,4.212058,7.754,0.998,0),
 pad(9, "T", -1871.405,-1615.661,5.152,3.822874,4.210,1.000,0),
 pad(10,"T", -907.530,-1721.571,2.409,1.371260,1.467,1.000,0),
 pad(11,"HT",565.192,-1449.708,4.214,4.901332,3.272,1.000,0),
 pad(12,"T", -4395.427,266.902,10.787,0.152019,9.845,1.000,0),
 pad(13,"T", -2602.890,1406.560,8.514,5.656519,7.572,1.000,22017),
 pad(14,"A", -6730.559,2734.865,14.527,2.627984,13.585,1.000,0),
 pad(15,"T", -6338.194,428.332,7.194,2.303269,6.252,1.000,0),
 pad(16,"AT",-7137.887,3485.458,7.272,2.758627,6.330,1.000,0),
 pad(17,"T", -7617.544,4926.286,7.320,4.829519,6.378,1.000,0),
 pad(18,"T", -2746.529,3951.970,24.324,3.847042,23.382,1.000,0),
 pad(19,"T", 441.977,269.111,2.152,3.252728,1.210,1.000,134145),
},{
 -- Single places: {point, x, y, survey_z, heading, ground}
 {"p01",-2783.61,-4224.998,2.261,3.091929,1.32},
 {"p02",-2800.372,-4253.257,2.229,3.729291,1.287},
 {"p02",-2797.765,-4298.337,2.599,3.458513,1.656},
 {"p11",468.662,-1470.54,4.867,5.04699,3.925},
 {"p11",460.635,-1416.88,4.442,3.53328,3.5},
 {"p11",495.293,-1362.097,4.493,3.10197,3.551},
},{
 -- Drawn zones: point={{x, y, ground}, ...}
 p02={{-2800.531,-4260.881,1.287},{-2772.665,-4291.017,1.319},{-2786.211,-4316.912,1.315},{-2769.527,-4318.864,1.171}},
},{
 -- Single points without a direction: {point, x, y, ground}
 {"p01",-2777.76,-4199.469,1.392},
 {"p01",-2786.799,-4200.667,1.316},
 {"p01",-2789.806,-4246.999,1.287},
 {"p03",-2620.077,-4534.415,2.227},
 {"p03",-2621.397,-4627.844,1.81},
 {"p14",-6722.917,2744.083,13.585},
 {"p14",-6743.181,2719.855,13.584},
 {"p14",-6761.7,2698.093,13.584},
 {"p14",-6728.126,2740.647,13.585},
 {"p14",-6725.493,2737.657,13.585},
 {"p14",-6738.286,2722.739,13.585},
 {"p14",-6746.47,2723.378,13.584},
})
