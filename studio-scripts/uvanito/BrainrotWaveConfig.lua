local Waves={MaxWaves=1000}
function Waves.Count(wave)
 return ({6,8,12})[wave] or math.min(40,14+2*(wave-4))
end
function Waves.EnemyAt(wave,index)
 if wave<4 then return "FrigoCamello" end
 local interval=wave>=8 and 2 or wave>=5 and 3 or 4
 return (index-1)%interval==0 and "UvanitoPecorarito" or "FrigoCamello"
end
return Waves
