-- CIA RC4 | 19 positions relevees par DAN en jeu avec F12.
-- z = SOL + 0.500 (garde au sol constante pour la creation).
-- Le repere de retrait et la creation utilisent le meme XYZ. Aucun decalage XY.
-- Points 07, 13 et 19 conserves mais exclus par le service RC3 (interieurs).
-- heading : radians; survey_z : altitude du personnage lors du releve.
-- Les types A/AT acceptent helicos, avions et jets selon la classification fournie.
local function pad(n,kind,x,y,survey_z,heading,ground,normal,interior)
 local air=kind=="A" or kind=="AT"
 return {id=string.format("p%02d",n),name=string.format("Point %02d",n),category=kind,
  x=x,y=y,z=ground+0.5,survey_z=survey_z,ground=ground,normal=normal,heading=heading,interior=interior,
  ground_vehicle=kind=="T" or kind=="AT",heli=air,plane=air,jet=air}
end
return {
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
 pad(11,"AT",565.192,-1449.708,4.214,4.901332,3.272,1.000,0),
 pad(12,"T", -4395.427,266.902,10.787,0.152019,9.845,1.000,0),
 pad(13,"T", -2602.890,1406.560,8.514,5.656519,7.572,1.000,22017),
 pad(14,"A", -6730.559,2734.865,14.527,2.627984,13.585,1.000,0),
 pad(15,"T", -6338.194,428.332,7.194,2.303269,6.252,1.000,0),
 pad(16,"AT",-7137.887,3485.458,7.272,2.758627,6.330,1.000,0),
 pad(17,"T", -7617.544,4926.286,7.320,4.829519,6.378,1.000,0),
 pad(18,"T", -2746.529,3951.970,24.324,3.847042,23.382,1.000,0),
 pad(19,"T", 441.977,269.111,2.152,3.252728,1.210,1.000,134145),
}
