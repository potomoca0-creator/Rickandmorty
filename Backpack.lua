local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local Workspace=game:GetService("Workspace")
local AssetService=game:GetService("AssetService")
local player=Players.LocalPlayer

local function notify(text)
	task.spawn(function()
		for _=1,10 do
			local ok=pcall(function()
				game:GetService("StarterGui"):SetCore("SendNotification",{Title="Рюкзак",Text=text,Duration=15})
			end)
			if ok then break end
			task.wait(.5)
		end
	end)
end

local MODEL_NAME="RickBackpackVisual"
local ENV=(getgenv and getgenv()) or _G
local CFG={
	MAX_ITEMS=8,
	REFRESH_DELAY=.2,
	CHARM_SCALE=1.1,
	LIGHT=true,
	ANTS=true,
}
if ENV.__RickBackpackCleanup then pcall(ENV.__RickBackpackCleanup) end

local rgb=Color3.fromRGB
local C={
	FABRIC=rgb(36,52,36),FABRIC2=rgb(26,38,28),PANEL=rgb(44,72,46),
	LEATHER=rgb(158,102,56),LEATHER_D=rgb(98,62,36),GOLD=rgb(214,174,88),
	STEEL=rgb(196,200,210),DARK=rgb(24,26,32),STITCH=rgb(244,222,164),
	LINING=rgb(236,226,196),BOTTLE=rgb(36,140,150),VINE=rgb(58,94,46),
	MOSS={rgb(20,84,42),rgb(34,122,50),rgb(56,156,56),rgb(92,188,62),rgb(140,216,76),rgb(192,238,112)},
}
local MAT=Enum.Material
local FABRIC,LEATHER,METAL,SMOOTH=MAT.SmoothPlastic,MAT.SmoothPlastic,MAT.Metal,MAT.SmoothPlastic
local W,H,D,T=1.56,1.9,.78,.09
local halfW,halfH,halfD=W/2,H/2,D/2
local FLOOR_Y=-halfH+.16
local INNER_X=.62
local MAX_ITEM_H=halfH+.5-FLOOR_Y
local ITEM_DEPTH=D-2*T-.08
local ITEM_GROW=3
local WALL_X,WALL_Z=.66,.28
local PI=math.pi
local UPV=Vector3.new(0,1,0)

local function clamp(x,a,b) return math.max(a,math.min(b,x)) end

local function setupPart(p)
	p.Anchored=false
	p.CanCollide=false
	p.CanTouch=false
	p.CanQuery=false
	p.Massless=true
end

local function mk(parent,root,o)
	local p=Instance.new("Part")
	p.Name=o.n or "Part"
	if o.shape then p.Shape=o.shape end
	p.Size=o.s
	p.Color=o.c or C.FABRIC
	p.Material=o.m or SMOOTH
	p.Transparency=o.t or 0
	p.Reflectance=o.refl or 0
	setupPart(p)
	p.CastShadow=(o.t or 0)<.5 and o.s.Magnitude>.6
	p.TopSurface=Enum.SurfaceType.Smooth
	p.BottomSurface=Enum.SurfaceType.Smooth
	local w=Instance.new("Weld")
	w.Part0=root
	w.Part1=p
	w.C0=o.cf or CFrame.new()
	w.Parent=p
	p.Parent=parent
	return p,w
end

-- плоский овал (лепесток, лист, крыло)
local function ell(parent,root,o)
	local p,w=mk(parent,root,o)
	local m=Instance.new("SpecialMesh")
	m.MeshType=Enum.MeshType.Sphere
	m.Parent=p
	p.CastShadow=false
	return p,w
end

local function tinyRoot(name,parent)
	local r=Instance.new("Part")
	r.Name=name
	r.Size=Vector3.new(.05,.05,.05)
	r.Transparency=1
	setupPart(r)
	r.CastShadow=false
	r.Parent=parent
	return r
end

local function childRoot(name,parent,base,cf)
	local r=tinyRoot(name,parent)
	local w=Instance.new("Weld")
	w.Part0=base
	w.Part1=r
	w.C0=cf or CFrame.new()
	w.Parent=r
	return r,w
end

local function dashes(add,base,a,b,n,w,th,upv)
	local dir=b-a
	local u=dir.Unit
	local step=dir.Magnitude/n
	local up=upv or ((math.abs(u.Y)>.95) and Vector3.new(1,0,0) or UPV)
	for i=0,n-1 do
		local mid=a+u*(step*(i+.5))
		add({n="Stitch",s=Vector3.new(th,w,step*.55),cf=base*CFrame.lookAt(mid,mid+u,up),c=C.STITCH})
	end
end

local function ring(add,centerCF,radius,thick,n,color)
	local seg=2*radius*math.sin(PI/n)+thick*.8
	for i=0,n-1 do
		local a=i/n*PI*2
		local pos=Vector3.new(math.cos(a)*radius,math.sin(a)*radius,0)
		add({n="RingSeg",s=Vector3.new(seg,thick,thick),cf=centerCF*CFrame.new(pos)*CFrame.Angles(0,0,a+PI/2),c=color,m=METAL})
	end
end

local function buckle(add,x,y,z)
	add({n="BuckleTop",s=Vector3.new(.24,.03,.04),cf=CFrame.new(x,y+.065,z),c=C.GOLD,m=METAL})
	add({n="BuckleBot",s=Vector3.new(.24,.03,.04),cf=CFrame.new(x,y-.065,z),c=C.GOLD,m=METAL})
	add({n="BuckleL",s=Vector3.new(.03,.16,.04),cf=CFrame.new(x-.105,y,z),c=C.GOLD,m=METAL})
	add({n="BuckleR",s=Vector3.new(.03,.16,.04),cf=CFrame.new(x+.105,y,z),c=C.GOLD,m=METAL})
	add({n="BucklePin",s=Vector3.new(.15,.022,.03),cf=CFrame.new(x-.04,y,z+.012),c=C.STEEL,m=METAL})
end

local function frameAlong(pos,x)
	local up=(math.abs(x.Z)>.95) and Vector3.new(1,0,0) or Vector3.new(0,0,1)
	local z=x:Cross(up).Unit
	return CFrame.fromMatrix(pos,x,z:Cross(x),z)
end

local VERT=CFrame.Angles(0,0,math.rad(90))
local FACE=CFrame.Angles(0,math.rad(90),0)
local DIAMOND=CFrame.Angles(0,0,math.rad(45))

------------------------------------------------------------------ предметы
local meshCache={}
local function meshNative(id)
	if meshCache[id]~=nil then return meshCache[id] or nil end
	local ok,mp=pcall(function() return AssetService:CreateMeshPartAsync(Content.fromUri(id)) end)
	if not ok then
		ok,mp=pcall(function() return AssetService:CreateMeshPartAsync(id) end)
	end
	local size=false
	if ok and mp then
		size=mp.MeshSize
		mp:Destroy()
	end
	meshCache[id]=size
	return size or nil
end

local function isJunkPart(p)
	local n=string.gsub(string.lower(p.Name),"[%s_%-%d]","")
	if n=="handle" then n="" end
	local side=string.find(n,"left") or string.find(n,"right") or string.find(n,"fake")
	if n=="arm" or n=="hand" or (side and (string.find(n,"arm") or string.find(n,"hand"))) then return true end
	if string.find(n,"hitbox") or string.find(n,"hurtbox") then return true end
	if p.ClassName=="Part" and p.Shape~=Enum.PartType.Cylinder and not p:FindFirstChildWhichIsA("DataModelMesh") then
		local a,b,c=p.Size.X,p.Size.Y,p.Size.Z
		local lo,hi=math.min(a,b,c),math.max(a,b,c)
		local mid=a+b+c-lo-hi
		return math.abs(lo-1)<.15 and math.abs(mid-1)<.15 and math.abs(hi-2)<.2
	end
	return false
end

local function collectParts(tool)
	local list={}
	for _,d in ipairs(tool:GetDescendants()) do
		if #list>=24 then break end
		if d:IsA("BasePart") and d.Transparency<.95 and not isJunkPart(d) then
			if d.Name=="Handle" then
				table.insert(list,1,d)
			else
				list[#list+1]=d
			end
		end
	end
	return list
end

local function visualInfo(p)
	local mesh=p:FindFirstChildWhichIsA("DataModelMesh")
	if not mesh then return p.Size,Vector3.new(0,0,0) end
	local sc=mesh.Scale
	if mesh:IsA("SpecialMesh") and mesh.MeshType==Enum.MeshType.FileMesh then
		local native=mesh.MeshId~="" and meshNative(mesh.MeshId)
		if native then
			return Vector3.new(native.X*math.abs(sc.X),native.Y*math.abs(sc.Y),native.Z*math.abs(sc.Z)),mesh.Offset
		end
		return p.Size,mesh.Offset
	end
	return Vector3.new(p.Size.X*math.abs(sc.X),p.Size.Y*math.abs(sc.Y),p.Size.Z*math.abs(sc.Z)),mesh.Offset
end

local R90=math.rad(90)
local ORIENTS={
	CFrame.new(),
	CFrame.Angles(0,R90,0),
	CFrame.Angles(R90,0,0),
	CFrame.Angles(0,0,R90),
	CFrame.Angles(R90,0,0)*CFrame.Angles(0,R90,0),
	CFrame.Angles(0,0,R90)*CFrame.Angles(0,R90,0),
}

-- выбирает положение, в котором предмет ЛЕЖИТ: самая тонкая сторона смотрит вверх
local function fitItem(points,maxW,maxH,maxD,maxScale,tilt)
	local best
	for _,base in ipairs(ORIENTS) do
		local R=tilt and (tilt*base) or base
		local x1,y1,z1=math.huge,math.huge,math.huge
		local x2,y2,z2=-math.huge,-math.huge,-math.huge
		for _,pt in ipairs(points) do
			local v=R*pt
			x1,y1,z1=math.min(x1,v.X),math.min(y1,v.Y),math.min(z1,v.Z)
			x2,y2,z2=math.max(x2,v.X),math.max(y2,v.Y),math.max(z2,v.Z)
		end
		local sx,sy,sz=math.max(x2-x1,.001),math.max(y2-y1,.001),math.max(z2-z1,.001)
		local k=math.min(maxScale or 1,maxW/sx,maxH/sy,maxD/sz)
		local score=k*((sy<=math.min(sx,sz)*1.01) and 2 or 1)*((sx>=sz) and 1.05 or 1)
		if not best or score>best.score then
			best={score=score,k=k,R=R,size=Vector3.new(sx,sy,sz),center=Vector3.new((x1+x2)/2,(y1+y2)/2,(z1+z2)/2)}
		end
	end
	return best
end

------------------------------------------------------------------ фонарик с бабочкой
local function buildLantern(model,anchorRoot)
	local CS=CFG.CHARM_SCALE
	local lm=Instance.new("Model")
	lm.Name="ButterflyLantern"
	lm.Parent=model
	local root,weld=childRoot("LanternRoot",lm,anchorRoot)

	local function V(x,y,z) return Vector3.new(x,y,z)*CS end
	local function P(o) return mk(lm,root,o) end
	local BRASS,BRASS_D=rgb(206,160,78),rgb(112,82,40)
	local SIDE=.2
	local AP=SIDE*math.sqrt(3)/2

	local function hexSlab(y,side,h,color)
		for k=0,2 do
			P({n="Hex",s=V(side,h,side*math.sqrt(3)),cf=CFrame.new(V(0,y,0))*CFrame.Angles(0,k*PI/3,0),c=color,m=METAL})
		end
	end

	ring(P,CFrame.new(V(0,-.035,0)),.038*CS,.014*CS,10,BRASS)
	-- крыша слоями
	hexSlab(-.085,.055,.035,BRASS)
	hexSlab(-.113,.11,.026,BRASS_D)
	hexSlab(-.138,.165,.026,BRASS)
	hexSlab(-.163,.235,.022,BRASS_D)
	-- дно слоями
	hexSlab(-.535,.225,.024,BRASS_D)
	hexSlab(-.558,.17,.024,BRASS)
	hexSlab(-.581,.1,.022,BRASS_D)
	P({n="Finial",s=V(.05,.05,.02),cf=CFrame.new(V(0,-.62,0))*DIAMOND,c=BRASS,m=METAL})

	for i=0,5 do
		local a=i*PI/3+PI/6
		P({n="Post",s=V(.018,.36,.018),cf=CFrame.new(V(math.sin(a)*SIDE*.98,-.35,math.cos(a)*SIDE*.98)),c=BRASS,m=METAL})
		local b=i*PI/3
		local at=CFrame.new(V(math.sin(b)*AP,-.35,math.cos(b)*AP))*CFrame.Angles(0,b,0)
		P({n="Glass",s=V(SIDE,.355,.006),cf=at,c=rgb(200,235,255),t=.9,refl=.08})
		P({n="ArchL",s=V(.11,.01,.01),cf=at*CFrame.new(V(-.045,.15,0))*CFrame.Angles(0,0,.5),c=BRASS,m=METAL})
		P({n="ArchR",s=V(.11,.01,.01),cf=at*CFrame.new(V(.045,.15,0))*CFrame.Angles(0,0,-.5),c=BRASS,m=METAL})
		-- веночек из листьев на крыше
		ell(lm,root,{n="CapLeaf",s=V(.055,.008,.11),cf=CFrame.Angles(0,b,0)*CFrame.new(V(0,-.138,.17))*CFrame.Angles(.45,0,0),c=C.MOSS[3+i%3]})
		-- травка на дне
		ell(lm,root,{n="Grass",s=V(.022,.085,.008),cf=CFrame.Angles(0,b+.3,0)*CFrame.new(V(0,-.49,.11))*CFrame.Angles(.3,0,(i%2==0) and .25 or -.25),c=C.MOSS[2+i%3]})
	end

	-- бабочка
	local bf,bfW=childRoot("Butterfly",lm,root,CFrame.new(V(0,-.33,0)))
	ell(lm,bf,{n="Body",s=V(.02,.02,.11),c=rgb(30,20,44)})
	for _,sx in ipairs({-1,1}) do
		ell(lm,bf,{n="Antenna",s=V(.005,.005,.07),cf=CFrame.new(V(sx*.018,.006,-.078))*CFrame.Angles(.2,-sx*.45,0),c=rgb(30,20,44)})
	end
	local wings={}
	for _,sx in ipairs({-1,1}) do
		local wr,ww=childRoot("WingRoot",lm,bf)
		local function wing(n,sizeX,sizeZ,x,y,z,yaw,color,mat)
			ell(lm,wr,{n=n,s=V(sizeX,.005,sizeZ),cf=CFrame.new(V(sx*x,y,z))*CFrame.Angles(0,sx*yaw,0),c=color,m=mat})
		end
		-- три слоя на каждом крыле
		wing("UpEdge",.15,.098,.072,0,-.03,.4,rgb(28,18,70))
		wing("UpMain",.128,.078,.068,.003,-.03,.4,rgb(64,140,255))
		wing("UpGlow",.074,.042,.052,.006,-.024,.4,rgb(130,240,255),MAT.Neon)
		wing("LowEdge",.102,.084,.048,-.001,.036,-.6,rgb(28,18,70))
		wing("LowMain",.084,.066,.045,.002,.034,-.6,rgb(170,96,255))
		wing("LowGlow",.044,.032,.035,.005,.03,-.6,rgb(255,160,235),MAT.Neon)
		wings[#wings+1]={w=ww,sx=sx}
	end

	local sparks={}
	for i=1,5 do
		local p,w=mk(lm,root,{n="Spark",s=V(.016,.016,.004),c=rgb(255,236,150),m=MAT.Neon})
		sparks[i]={p=p,w=w,i=i}
	end

	if CFG.LIGHT then
		local lamp=P({n="Lamp",s=V(.05,.05,.05),cf=CFrame.new(V(0,-.33,0)),t=1})
		local l=Instance.new("PointLight")
		l.Color=rgb(150,205,255)
		l.Range=5
		l.Brightness=1.1
		l.Parent=lamp
	end

	local function anim(t)
		local hover=math.sin(t*2.1)*.035
		bfW.C0=CFrame.new(V(math.sin(t*1.3)*.012,-.33+hover,0))
			*CFrame.Angles(0,math.sin(t*.7)*.6,math.sin(t*1.1)*.15)
			*CFrame.Angles(math.rad(62),0,0)
		local flap=.12+.85*(.5+.5*math.sin(t*(8+2*math.sin(t*.5))))
		for _,wg in ipairs(wings) do
			wg.w.C0=CFrame.Angles(0,0,wg.sx*flap)
		end
		for _,s in ipairs(sparks) do
			local a=t*(.5+s.i*.07)+s.i*1.26
			s.w.C0=CFrame.new(V(math.cos(a)*.12,-.35+math.sin(t*.9+s.i*2)*.13,math.sin(a)*.12))*DIAMOND
			s.p.Transparency=.15+.75*(.5+.5*math.sin(t*3+s.i*1.9))
		end
	end

	return weld,anim
end

------------------------------------------------------------------ муравьи
local function buildAnts(model,root)
	local ants={}
	local RNG=Random.new(77)
	local BODY,LEG=rgb(64,24,12),rgb(24,10,6)
	local S=1.2
	local function V(x,y,z) return Vector3.new(x,y,z)*S end

	local function ant(path,normal,speed,start)
		local r,w=childRoot("Ant",model,root)
		local function body(n,sx,sy,sz,z,y)
			ell(model,r,{n=n,s=V(sx,sy,sz),cf=CFrame.new(V(0,y or 0,z)),c=BODY,refl=.08})
		end
		body("AntHead",.034,.024,.034,-.052,.003)
		body("AntChest",.022,.02,.046,-.016)
		body("AntWaist",.008,.008,.022,.012)
		body("AntBelly",.04,.03,.064,.048,.004)
		for _,sx in ipairs({-1,1}) do
			mk(model,r,{n="AntFeeler",s=V(.004,.004,.046),cf=CFrame.new(V(sx*.02,.008,-.084))*CFrame.Angles(0,-sx*.55,0),c=LEG})
		end
		local legs={}
		for i=1,3 do
			for _,sx in ipairs({-1,1}) do
				local _,lw=mk(model,r,{n="AntLeg",s=V(.05,.005,.005),c=LEG})
				legs[#legs+1]={
					w=lw,sx=sx,
					z=-.03+(i-1)*.017,
					yaw=({.75,0,-.75})[i],
					sign=((i+(sx>0 and 0 or 1))%2==0) and 1 or -1,
				}
			end
		end
		local total,lens=0,{}
		for i=1,#path do
			lens[i]=(path[i%#path+1]-path[i]).Magnitude
			total=total+lens[i]
		end
		ants[#ants+1]={
			w=w,legs=legs,path=path,lens=lens,total=total,n=normal,
			speed=speed,dist=start*total,phase=0,wait=0,next=RNG:NextNumber(2,6),
			dir=(path[2]-path[1]).Unit,
		}
	end

	local function V3(x,y,z) return Vector3.new(x,y,z) end
	local ry=halfH-.01+.064
	ant({V3(-halfW,ry,-halfD),V3(halfW,ry,-halfD),V3(halfW,ry,halfD),V3(-halfW,ry,halfD)},UPV,.22,0)
	local z=halfD+.236
	ant({V3(-.42,-.14,z),V3(.42,-.14,z),V3(.42,-.66,z),V3(-.42,-.66,z)},V3(0,0,1),.17,.1)
	ant({V3(.28,-.28,z),V3(-.28,-.28,z),V3(-.2,-.54,z),V3(.22,-.52,z)},V3(0,0,1),.13,.6)
	local lx=-(halfW+.3)
	ant({V3(lx,-.27,-.17),V3(lx,-.27,.17),V3(lx,-.74,.14),V3(lx,-.72,-.16)},V3(-1,0,0),.15,.3)
	local rx=halfW+.236
	ant({V3(rx,-.45,.11),V3(rx,-.45,-.11),V3(rx,-.66,-.1),V3(rx,-.68,.1)},V3(1,0,0),.11,.8)

	return function(dt,t,walk)
		for _,a in ipairs(ants) do
			local moving=true
			if a.wait>0 then
				a.wait=a.wait-dt
				moving=false
			else
				a.next=a.next-dt
				if a.next<=0 then
					a.wait=RNG:NextNumber(.3,1.1)
					a.next=RNG:NextNumber(2.5,7)
				end
			end
			if moving then
				local sp=a.speed*(1+walk*.6)
				a.dist=(a.dist+sp*dt)%a.total
				a.phase=a.phase+sp*dt*130
			end
			local left,i=a.dist,1
			while i<#a.path and left>a.lens[i] do
				left=left-a.lens[i]
				i=i+1
			end
			local from,to=a.path[i],a.path[i%#a.path+1]
			local seg=(to-from).Unit
			local mix=a.dir:Lerp(seg,math.min(1,dt*9))
			a.dir=mix.Magnitude>.01 and mix.Unit or seg
			local side=a.n:Cross(a.dir)
			local pos=from+seg*left+side*(math.sin(a.phase*.11)*.008)
			a.w.C0=CFrame.lookAt(pos,pos+a.dir,a.n)
			for _,l in ipairs(a.legs) do
				local swing=moving and math.sin(a.phase)*.45*l.sign or 0
				l.w.C0=CFrame.new(V(l.sx*.009,0,l.z))
					*CFrame.Angles(0,l.sx*(l.yaw+swing),0)
					*CFrame.Angles(0,0,-l.sx*.32)
					*CFrame.new(V(l.sx*.026,0,0))
			end
		end
	end
end

------------------------------------------------------------------ рюкзак
local function buildPack(character,torso,hum,hrp)
	local model=Instance.new("Model")
	model.Name=MODEL_NAME
	local tsz=torso.Size
	local isR15=(torso.Name=="UpperTorso")
	local baseCF=CFrame.new(0,isR15 and -.30 or -.06,tsz.Z/2+halfD+.03)
	local root=tinyRoot("PackRoot",model)
	local rootWeld=Instance.new("Weld")
	rootWeld.Part0=torso
	rootWeld.Part1=root
	rootWeld.C0=baseCF
	rootWeld.Parent=root

	local function A(o) return mk(model,root,o) end
	local function box(n,sx,sy,sz,x,y,z,c,m,t)
		return A({n=n,s=Vector3.new(sx,sy,sz),cf=CFrame.new(x,y,z),c=c,m=m,t=t})
	end

	local sways,vines,leaves,twinkles={},{},{},{}
	local hinge=CFrame.new(0,halfH+.04,halfD+.11)*CFrame.Angles(math.rad(-96),0,0)
	local bottomY=-halfH+.035

	box("Base",W+.08,.17,D+.08,0,bottomY,0,C.LEATHER_D,LEATHER)
	box("BaseTrim",W+.12,.04,D+.12,0,-halfH+.13,0,C.GOLD,METAL)
	for _,sx in ipairs({-1,1}) do
		for _,sz in ipairs({-1,1}) do
			box("Foot",.16,.05,.14,sx*.62,-halfH-.07,sz*.27,C.GOLD,METAL)
			box("CornerGuard",.2,.26,.2,sx*(halfW-.03),-halfH+.24,sz*(halfD-.03),C.LEATHER_D,LEATHER)
		end
	end
	local under=-halfH-.053
	for _,z in ipairs({-.18,.18}) do
		dashes(A,CFrame.new(),Vector3.new(-.5,under,z),Vector3.new(.5,under,z),9,.012,.02)
	end

	local inW,inD=W-2*T,D-2*T
	box("Floor",inW,.012,inD,0,FLOOR_Y-.006,0,C.MOSS[1])
	local wallBottom,wallTop=-halfH+.14,halfH-.02
	local wallH,wallY=wallTop-wallBottom,(wallTop+wallBottom)/2
	box("WallBody",W,wallH,T,0,wallY,-halfD+T/2,C.FABRIC,FABRIC)
	box("WallL",T,wallH,inD,-halfW+T/2,wallY,0,C.FABRIC,FABRIC)
	box("WallR",T,wallH,inD,halfW-T/2,wallY,0,C.FABRIC,FABRIC)
	box("WallFront",W,wallH,T,0,wallY,halfD-T/2,C.FABRIC,FABRIC)
	for _,sx in ipairs({-1,1}) do
		for _,sz in ipairs({-1,1}) do
			A({n="Edge",shape=Enum.PartType.Cylinder,s=Vector3.new(wallH,.2,.2),cf=CFrame.new(sx*halfW,wallY,sz*halfD)*VERT,c=C.FABRIC2})
		end
	end

	local pY,pH=-.40,.8
	box("PocketBody",W-.3,pH,.18,0,pY,halfD+.09,C.FABRIC,FABRIC)
	box("PocketPanel",W-.46,pH-.14,.04,0,pY-.01,halfD+.19,C.PANEL,FABRIC)
	box("PocketTrim",W-.26,.09,.24,0,pY-pH/2+.045,halfD+.12,C.LEATHER,LEATHER)
	local zipY=pY+pH/2
	box("ZipTape",W-.3,.08,.22,0,zipY-.04,halfD+.115,C.DARK,FABRIC)
	for i=0,14 do
		box("ZipTooth",.04,.025,.045,-.53+i*.075,zipY+.01,halfD+.12,C.STEEL,METAL)
	end
	box("ZipSlider",.1,.05,.09,.36,zipY+.03,halfD+.12,C.GOLD,METAL)
	ell(model,root,{n="ZipLeaf",s=Vector3.new(.06,.15,.014),cf=CFrame.new(.36,zipY-.07,halfD+.235),c=C.MOSS[4]})
	for _,sx in ipairs({-1,1}) do
		dashes(A,CFrame.new(),Vector3.new(sx*.48,pY-.28,halfD+.213),Vector3.new(sx*.48,pY+.24,halfD+.213),8,.018,.01)
	end
	dashes(A,CFrame.new(),Vector3.new(-.46,pY-.28,halfD+.213),Vector3.new(.46,pY-.28,halfD+.213),12,.018,.01)

	A({n="Badge",shape=Enum.PartType.Cylinder,s=Vector3.new(.025,.22,.22),cf=CFrame.new(0,.22,halfD+.014)*FACE,c=C.LEATHER_D})
	ring(A,CFrame.new(0,.22,halfD+.032),.1,.018,14,C.GOLD)
	A({n="BadgeGem",s=Vector3.new(.075,.075,.03),cf=CFrame.new(0,.22,halfD+.04)*DIAMOND,c=rgb(96,224,140),m=MAT.Neon})

	local rimY=halfH-.01
	box("RimF",W+.2,.09,.16,0,rimY,-halfD,C.LEATHER,LEATHER)
	box("RimB",W+.2,.09,.16,0,rimY,halfD,C.LEATHER,LEATHER)
	box("RimL",.16,.09,D-.16,-halfW,rimY,0,C.LEATHER,LEATHER)
	box("RimR",.16,.09,D-.16,halfW,rimY,0,C.LEATHER,LEATHER)

	do
		local function L(o)
			o.cf=hinge*o.cf
			return mk(model,root,o)
		end
		L({n="Flap",s=Vector3.new(W-.06,.07,.46),cf=CFrame.new(0,0,-.23),c=C.PANEL})
		L({n="FlapEdge",s=Vector3.new(W-.02,.09,.07),cf=CFrame.new(0,0,-.47),c=C.LEATHER})
		for _,sx in ipairs({-.36,.36}) do
			L({n="FlapStrap",s=Vector3.new(.13,.03,.6),cf=CFrame.new(sx,-.045,-.3),c=C.LEATHER})
			buckle(A,sx,halfH-.5,halfD+.235)
		end
	end

	do
		local sx=-(halfW+.16)
		box("SidePocket",.24,.72,.54,sx,-.50,0,C.FABRIC2,FABRIC)
		box("SideElastic",.255,.06,.555,sx,-.17,0,C.GOLD,FABRIC)
		box("SideBase",.26,.07,.56,sx,-.86,0,C.LEATHER_D,LEATHER)
		A({n="Bottle",shape=Enum.PartType.Cylinder,s=Vector3.new(.82,.2,.2),cf=CFrame.new(sx,-.38,0)*VERT,c=C.BOTTLE,m=METAL})
		A({n="BottleCap",shape=Enum.PartType.Cylinder,s=Vector3.new(.09,.15,.15),cf=CFrame.new(sx,.075,0)*VERT,c=C.GOLD,m=METAL})
	end
	do
		local px=halfW+.115
		box("PouchBody",.17,.46,.4,px,-.52,0,C.FABRIC2,FABRIC)
		box("PouchPanel",.02,.3,.3,px+.09,-.56,0,C.PANEL,FABRIC)
		box("PouchLid",.19,.13,.42,px,-.315,0,C.LEATHER,LEATHER)
		box("PouchBase",.18,.05,.41,px,-.765,0,C.LEATHER_D,LEATHER)
		dashes(A,CFrame.new(),Vector3.new(px+.1,-.31,-.18),Vector3.new(px+.1,-.31,.18),7,.014,.01)
	end
	for _,sx in ipairs({-1,1}) do
		local x=sx*(halfW+.024)
		box("SideStrap",.04,.1,D-.02,x,.12,0,C.LEATHER,LEATHER)
		local bx,bz=sx*(halfW+.05),.24
		box("SBuckleT",.05,.03,.24,bx,.185,bz,C.GOLD,METAL)
		box("SBuckleB",.05,.03,.24,bx,.055,bz,C.GOLD,METAL)
		box("SBuckleF",.05,.16,.03,bx,.12,bz-.105,C.GOLD,METAL)
		box("SBuckleK",.05,.16,.03,bx,.12,bz+.105,C.GOLD,METAL)
	end

	local tabY=.62
	local tabEndX=halfW+.72
	box("TabBase",.06,.24,.2,halfW+.08,tabY,0,C.LEATHER_D,LEATHER)
	box("CharmTab",.66,.11,.05,halfW+.41,tabY,0,C.LEATHER,LEATHER)
	box("Rivet",.06,.06,.02,halfW+.17,tabY,.03,C.GOLD,METAL)
	ring(A,CFrame.new(tabEndX,tabY-.04,0),.065,.018,10,C.GOLD)
	local ANCHOR=Vector3.new(tabEndX,tabY-.105,0)

	if CFG.LIGHT then
		local lamp=box("InnerLamp",.05,.05,.05,0,halfH-.15,.1,C.LINING,SMOOTH,1)
		local l=Instance.new("PointLight")
		l.Color=rgb(255,226,180)
		l.Range=3.5
		l.Brightness=.8
		l.Parent=lamp
	end

	---------------- листья, цветы, внутренность
	do
		local RNG=Random.new(1207)
		local function rnd(a,b) return RNG:NextNumber(a,b) end
		local G=C.MOSS

		local function faceAt(pos,n,up)
			n=n.Unit
			up=up or ((math.abs(n.Y)>.9) and Vector3.new(0,0,1) or UPV)
			return CFrame.lookAt(pos,pos-n,up)
		end
		local function growCF(pos,n,ref)
			n=n.Unit
			ref=ref or ((math.abs(n.Y)>.9) and Vector3.new(0,0,1) or UPV)
			local x=(ref-n*ref:Dot(n)).Unit
			return CFrame.fromMatrix(pos,x,n)
		end

		-- один живой лист: растёт из pos в сторону dir, лежит на поверхности с нормалью n
		local function leaf(rt,pos,dir,n,len,col,amp,lift)
			dir=dir.Unit
			local base=CFrame.lookAt(pos,pos+dir,n)*CFrame.Angles(lift or 0,0,0)
			local off=CFrame.new(0,0,-len*.48)
			local p,w=ell(model,rt,{n="Leaf",s=Vector3.new(len*.56,.014,len),cf=base*off,c=col})
			mk(model,p,{n="LeafRib",s=Vector3.new(.008,.017,len*.78),c=col:Lerp(G[6],.6)})
			if amp and amp>0 then
				leaves[#leaves+1]={w=w,base=base,off=off,amp=amp,spd=rnd(2,3),ph=pos.X*3+pos.Y*5+pos.Z*4}
			end
		end

		-- слои листьев внахлёст, как черепица
		local function layers(face,hu,hv,rows,cols,len,skip)
			local n=face:VectorToWorldSpace(Vector3.new(0,0,1))
			local down=face:VectorToWorldSpace(Vector3.new(0,-1,0))
			local right=face:VectorToWorldSpace(Vector3.new(1,0,0))
			for r=0,rows-1 do
				local v=hv-r*(2*hv/rows)
				for c=0,cols-1 do
					local u=-hu+(2*hu/cols)*(c+.5)+((r%2==0) and -.02 or .02)
					local pos=(face*CFrame.new(u,v,.012+(rows-r)*.005)).Position
					if not (skip and skip(pos)) then
						local shade=clamp(5-r+RNG:NextInteger(-1,0),1,6)
						leaf(root,pos,down+right*rnd(-.3,.3),n,len*rnd(.9,1.12),G[shade],.14,.07)
					end
				end
			end
		end

		-- боковые стенки
		layers(faceAt(Vector3.new(halfW,.45,0),Vector3.new(1,0,0)),.3,.44,6,4,.2,function(p)
			return (p.Y>.02 and p.Y<.28) or (p.Y>.5 and p.Y<.86 and math.abs(p.Z)<.15)
		end)
		layers(faceAt(Vector3.new(-halfW,.45,0),Vector3.new(-1,0,0)),.3,.44,6,4,.2,function(p)
			return p.Y<.28 and p.Y>.02
		end)

		-- клапан
		local Nf=hinge:VectorToWorldSpace(Vector3.new(0,-1,0))
		local Df=hinge:VectorToWorldSpace(Vector3.new(0,0,-1))
		local Rt=hinge:VectorToWorldSpace(Vector3.new(1,0,0))
		for r=0,2 do
			for c=0,9 do
				local x=-.68+c*.151+((r%2==0) and 0 or .04)
				if math.abs(math.abs(x)-.36)>.1 then
					local pos=(hinge*CFrame.new(x,-.048-(3-r)*.006,-.01-r*.125)).Position
					leaf(root,pos,Df+Rt*rnd(-.25,.25),Nf,.2*rnd(.9,1.1),G[5-r],.15,.06)
				end
			end
		end

		-- каскад по передним углам
		for _,sx in ipairs({-1,1}) do
			local n=Vector3.new(sx,0,1)
			for i=0,12 do
				local pos=Vector3.new(sx*(halfW+.07),.88-i*.13,halfD+.07)
				local dir=Vector3.new(sx*((i%2==0) and .9 or -.5),-1,(i%2==0) and -.5 or .7)
				leaf(root,pos,dir,n,.18*rnd(.85,1.15),G[2+(i%4)],.2,.12)
			end
		end

		-- воротник вокруг верха (два слоя)
		for layer=1,2 do
			local len=(layer==1) and .2 or .14
			local y=rimY+(layer==1 and .0 or .03)
			for i=0,6 do
				local z=-.32+i*.105
				for _,sx in ipairs({-1,1}) do
					leaf(root,Vector3.new(sx*(halfW+.07),y,z),Vector3.new(sx,.15*layer,rnd(-.6,.6)),UPV,len,G[2+layer*2-(i%2)],.16,.1)
				end
			end
		end

		-- плечевые лямки
		for _,s in ipairs({-1,1}) do
			for i=0,5 do
				local pos=Vector3.new(s*tsz.X*.36,tsz.Y/2+.072+i*.002,tsz.Z*.5-i*tsz.Z*.2)
				leaf(torso,pos,Vector3.new((i%2==0) and .6 or -.6,0,-1),UPV,.17,G[2+i%4],.12,.08)
			end
		end

		-- листики на значке и на дне
		for i=1,12 do
			local a=i/12*PI*2
			local d=Vector3.new(math.cos(a),math.sin(a),0)
			leaf(root,Vector3.new(0,.22,halfD+.02)+d*.1,d,Vector3.new(0,0,1),.13,G[2+i%4],.12,.06)
		end
		for i=1,8 do
			local a=i/8*PI*2
			leaf(root,Vector3.new(0,-halfH-.065,0),Vector3.new(math.cos(a),0,math.sin(a)*.55),Vector3.new(0,-1,0),.3,G[2+i%4])
		end

		---------------- внутренность: вечернее небо, холмы из листьев, огоньки
		local skyColors={rgb(255,196,140),rgb(226,130,160),rgb(122,92,170),rgb(44,52,112)}
		local y0,y1=FLOOR_Y,halfH-.06
		local bandH=(y1-y0)/4
		for _,side in ipairs({-1,1}) do
			local zw=side*(inD/2-.004)
			local nIn=Vector3.new(0,0,-side)
			for i=1,4 do
				box("Sky",inW,bandH,.006,0,y0+bandH*(i-.5),zw,skyColors[i])
			end
			for row=1,3 do
				local count=8+row
				for i=0,count-1 do
					local x=-inW/2+.06+(inW-.12)*i/(count-1)
					local pos=Vector3.new(x,FLOOR_Y,zw-side*(.006+row*.005))
					local len=(.62-row*.13)*rnd(.75,1.15)
					leaf(root,pos,Vector3.new(rnd(-.2,.2),1,0),nIn,len,G[row*2-1],row==3 and .06 or 0)
				end
			end
			for i=1,9 do
				local x=rnd(-inW/2+.08,inW/2-.08)
				local y=rnd(.2,y1-.08)
				local s=rnd(.018,.032)
				local p=A({n="Star",s=Vector3.new(s,s,.004),cf=CFrame.new(x,y,zw-side*.008)*DIAMOND,c=rgb(255,244,200),m=MAT.Neon})
				twinkles[#twinkles+1]={p=p,ph=rnd(0,6),spd=rnd(1.5,3.5)}
			end
			-- гирлянда огоньков
			for i=0,10 do
				local x=-inW/2+.06+(inW-.12)*i/10
				local y=halfH-.14-math.abs(math.sin(i/10*PI*3))*.07
				local zl=zw-side*.028
				box("Wire",inW/10,.005,.005,x,y+.016,zl,C.DARK)
				local p=A({n="Fairy",s=Vector3.new(.026,.026,.016),cf=CFrame.new(x,y,zl)*DIAMOND,c=(i%2==0) and rgb(255,214,120) or rgb(150,235,255),m=MAT.Neon})
				twinkles[#twinkles+1]={p=p,ph=i*.9,spd=3}
			end
		end
		for _,sx in ipairs({-1,1}) do
			local xw=sx*(inW/2-.004)
			local nIn=Vector3.new(-sx,0,0)
			box("InnerSide",.006,y1-y0,inD,xw,(y0+y1)/2,0,rgb(30,66,58))
			for r=0,3 do
				for c=0,3 do
					local pos=Vector3.new(xw-sx*(.008+(3-r)*.003),y1-r*.38,-inD/2+.08+c*.15)
					leaf(root,pos,Vector3.new(0,-1,rnd(-.4,.4)),nIn,.22,G[clamp(5-r,1,6)],.05)
				end
			end
		end
		for i=1,22 do
			local pos=Vector3.new(rnd(-.55,.55),FLOOR_Y+.002+(i%3)*.004,rnd(-.2,.2))
			local a=rnd(0,PI*2)
			leaf(root,pos,Vector3.new(math.cos(a),0,math.sin(a)),UPV,.17,G[2+i%4])
		end
		box("InnerTrimF",inW,.035,.02,0,halfH-.06,inD/2-.012,C.GOLD,METAL)
		box("InnerTrimB",inW,.035,.02,0,halfH-.06,-inD/2+.012,C.GOLD,METAL)

		---------------- папоротники и цветы
		local function pivot(cf,amp,spd,ph)
			local pr,w=childRoot("Pivot",model,root,cf)
			sways[#sways+1]={w=w,pos=cf.Position,rot=cf.Rotation,amp=amp,spd=spd,ph=ph}
			return pr
		end
		local function fern(P,N,Gd,L,ph,amp)
			N,Gd=N.Unit,Gd.Unit
			local gdir=(Gd+N*.5).Unit
			local nperp=(N-gdir*N:Dot(gdir)).Unit
			local pr=pivot(CFrame.fromMatrix(P,gdir:Cross(nperp),gdir,nperp),amp,rnd(1.6,2.4),ph)
			local NS=6
			local seg=L/NS
			local curl=rnd(.17,.25)
			local pos=Vector3.new()
			for i=0,NS-1 do
				local a=.12+i*curl
				local d=Vector3.new(0,math.cos(a),math.sin(a))
				local nxt=pos+d*seg
				mk(model,pr,{n="FernStem",s=Vector3.new(.014,.014,seg*1.08),cf=CFrame.lookAt((pos+nxt)/2,nxt,Vector3.new(1,0,0)),c=rgb(58,98,52)})
				local frame=CFrame.fromMatrix(nxt,Vector3.new(1,0,0),Vector3.new(0,-math.sin(a),math.cos(a)))
				local ll=L*.3*(1-.72*(i/NS))
				for _,sd in ipairs({-1,1}) do
					ell(model,pr,{n="FernLeaf",s=Vector3.new(ll,.008,seg*1.3),cf=frame*CFrame.Angles(0,sd*.5,sd*.22)*CFrame.new(sd*ll/2,0,0),c=G[RNG:NextInteger(3,5)]})
				end
				pos=nxt
			end
		end
		local function flower(P,N,s,color)
			local pr=pivot(growCF(P,N),.9,rnd(2,3),rnd(0,6))
			mk(model,pr,{n="FlowerStem",s=Vector3.new(.01,.11*s,.01),cf=CFrame.new(0,.055*s,0),c=rgb(64,112,54)})
			local hy=.115*s
			for layer=1,2 do
				local pl=(layer==1) and .085*s or .055*s
				for i=1,5 do
					local a=i/5*PI*2+layer*.63
					ell(model,pr,{n="Petal",s=Vector3.new(pl*.55,.008,pl),cf=CFrame.new(0,hy+layer*.008,0)*CFrame.Angles(0,a,0)*CFrame.Angles(.25*layer,0,0)*CFrame.new(0,0,-pl*.45),c=(layer==1) and color or color:Lerp(Color3.new(1,1,1),.45)})
				end
			end
			mk(model,pr,{n="FlowerCore",s=Vector3.new(.022,.012,.022)*s,cf=CFrame.new(0,hy+.032,0)*CFrame.Angles(0,PI/4,0),c=rgb(255,206,70),m=MAT.Neon})
		end

		fern(Vector3.new(-.48,.02,halfD+.12),Vector3.new(-.3,.2,1),UPV,.46,.0,.9)
		fern(Vector3.new(-halfW+.02,rimY+.03,.2),Vector3.new(-1,.2,0),UPV,.5,1.3,.9)
		fern(Vector3.new(halfW-.02,rimY+.03,-.18),Vector3.new(1,.2,0),UPV,.5,2.1,.9)
		fern(Vector3.new(.55,.02,halfD+.12),Vector3.new(.35,.2,1),UPV,.38,3.3,.9)

		local pink,white,gold,blue=rgb(255,150,192),rgb(235,225,255),rgb(255,206,80),rgb(130,170,255)
		flower(Vector3.new(-.15,.02,halfD+.14),Vector3.new(0,1,.6),1.1,white)
		flower(Vector3.new(.16,.02,halfD+.15),Vector3.new(0,1,.8),.9,pink)
		flower(Vector3.new(-halfW+.02,rimY+.06,.0),Vector3.new(-.6,1,.3),1.0,gold)
		flower(Vector3.new(halfW-.02,rimY+.06,.12),Vector3.new(.6,1,.3),1.0,blue)
		flower(Vector3.new(-halfW-.04,.36,.2),Vector3.new(-1,.4,.4),.95,pink)
		flower(Vector3.new(halfW+.04,.34,.22),Vector3.new(1,.4,.4),.85,white)
		flower(Vector3.new(.62,-.72,halfD+.15),Vector3.new(.2,.5,1),.8,gold)
		flower(Vector3.new(-.62,-.72,halfD+.15),Vector3.new(-.2,.5,1),.8,blue)

		---------------- лианы
		local function vine(anchor,n,seg,out,ph)
			local v={anchor=anchor,n=n,seg=seg,out=out,ph=ph,w={},lv={},frames={}}
			for j=1,n do
				local th=.026*(1-.35*j/n)
				local _,w=mk(model,root,{n="Vine",s=Vector3.new(seg*1.15,th,th),c=C.VINE})
				v.w[j]=w
				if j%2==0 then
					for _,sd in ipairs({-1,1}) do
						local _,lw=ell(model,root,{n="VineLeaf",s=Vector3.new(.055,.009,.1),c=G[RNG:NextInteger(3,5)]})
						v.lv[#v.lv+1]={w=lw,j=j,off=CFrame.new(0,0,sd*.02)*CFrame.Angles(0,sd*.7,0)*CFrame.new(0,0,sd*.045)}
					end
				end
			end
			local _,tw=ell(model,root,{n="VineTip",s=Vector3.new(.09,.012,.035),c=G[5]})
			v.tip=tw
			vines[#vines+1]=v
		end
		vine(Vector3.new(-(halfW+.09),halfH-.02,-.34),9,.11,-.08,.0)
		vine(Vector3.new(-(halfW+.1),halfH,.02),6,.1,-.1,3.1)
		vine(Vector3.new(halfW+.09,halfH-.02,-.36),9,.1,.08,4.4)
		vine(Vector3.new(halfW+.09,halfH,.36),8,.1,.08,5.6)
		vine(Vector3.new(-.6,halfH-.04,halfD+.18),8,.09,-.05,.8)
		vine(Vector3.new(.62,halfH-.04,halfD+.18),7,.09,.05,3.9)
	end

	---------------- лямки на теле
	do
		local sx,sy,sz=tsz.X,tsz.Y,tsz.Z
		local function TT(o) return mk(model,torso,o) end
		for _,s in ipairs({-1,1}) do
			local x=s*sx*.36
			local len=sy*.74
			local yc=sy/2-len/2+.03
			TT({n="StrapTop",s=Vector3.new(.3,.07,sz+.12),cf=CFrame.new(x,sy/2+.03,0),c=C.FABRIC2})
			TT({n="StrapPad",s=Vector3.new(.3,len,.07),cf=CFrame.new(x,yc,-sz/2-.035),c=C.FABRIC2})
			TT({n="StrapWeb",s=Vector3.new(.17,len-.04,.085),cf=CFrame.new(x,yc,-sz/2-.04),c=C.LEATHER})
			TT({n="StrapAdj",s=Vector3.new(.22,.07,.09),cf=CFrame.new(x,yc-len/2+.03,-sz/2-.045),c=C.GOLD,m=METAL})
		end
		TT({n="SternumStrap",s=Vector3.new(sx*.72-.3,.09,.03),cf=CFrame.new(0,sy*.12,-sz/2-.095),c=C.LEATHER})
		TT({n="SternumBuckle",s=Vector3.new(.14,.12,.045),cf=CFrame.new(0,sy*.12,-sz/2-.107),c=C.GOLD,m=METAL})
	end

	---------------- фонарик на цепочке и муравьи
	local lanternWeld,lanternAnim=buildLantern(model,root)
	local antStep=CFG.ANTS and buildAnts(model,root)

	local NL,SEG=6,.055
	local links={}
	for j=1,NL do
		local _,w=mk(model,root,{n="Link",s=Vector3.new(SEG*1.15,.042,.014),cf=CFrame.new(ANCHOR),c=C.STEEL,m=METAL,refl=.25})
		links[j]={w=w,rot=CFrame.Angles((j%2)*PI/2,0,0)}
	end

	---------------- предметы внутри
	local itemsFolder=Instance.new("Folder")
	itemsFolder.Name="Items"
	itemsFolder.Parent=model
	local items={}

	local function getTools()
		local list={}
		local bp=player:FindFirstChildOfClass("Backpack")
		if bp then
			for _,t in ipairs(bp:GetChildren()) do
				if t:IsA("Tool") and #list<CFG.MAX_ITEMS then list[#list+1]=t end
			end
		end
		return list
	end

	local gen=0
	local function addItem(tool,myGen,index,cx,z,cellW,depth)
		local parts=collectParts(tool)
		local usableW=cellW-.09
		local hash=0
		for i=1,#tool.Name do
			hash=(hash*31+string.byte(tool.Name,i))%997
		end
		local points={}
		local function addBox(rel,off,size)
			local hs=size/2
			for sx=-1,1,2 do
				for sy=-1,1,2 do
					for sz=-1,1,2 do
						points[#points+1]=rel*(off+Vector3.new(hs.X*sx,hs.Y*sy,hs.Z*sz))
					end
				end
			end
		end
		local ref=parts[1]
		if not ref then return end
		for _,p in ipairs(parts) do
			local size,off=visualInfo(p)
			addBox(ref.CFrame:ToObjectSpace(p.CFrame),off,size)
		end
		if myGen~=gen or not itemsFolder.Parent then return end
		local rng=Random.new(hash+index*131)
		-- предметы лежат ровно на полу, только слегка повёрнуты вокруг вертикали
		local tiltZ=rng:NextNumber(-.03,.03)
		local tiltX=rng:NextNumber(-.02,.02)
		local tiltY=rng:NextNumber(-.35,.35)
		local straight=fitItem(points,usableW,MAX_ITEM_H,depth,ITEM_GROW)
		local fit
		for _,f in ipairs({1,.6,.3,0}) do
			fit=fitItem(points,usableW,MAX_ITEM_H,depth,ITEM_GROW,CFrame.Angles(tiltX*f,tiltY*f,tiltZ*f))
			if fit.k>=straight.k*.88 then break end
		end
		local k=fit.k
		local ex,h,ez=fit.size.X*k,fit.size.Y*k,fit.size.Z*k
		local bottom=FLOOR_Y+.014
		local target=Vector3.new(cx,bottom+h/2,z)
		local itemCF=CFrame.new(target-fit.center*k)*fit.R
		local lever=math.max(math.min(h,halfH-bottom),.25)
		local function limit(room,maxAngle)
			return math.min(maxAngle,math.asin(clamp(room/lever,0,1)))
		end
		local left,right=cx-ex/2,cx+ex/2
		local item={
			parts={},
			pivot=Vector3.new(cx,bottom,z),
			hw=ex/2,
			hd=ez/2,
			azMax=limit(math.min(left+WALL_X,left-(cx-cellW/2)+.12),.08),
			azMin=-limit(math.min(WALL_X-right,(cx+cellW/2)-right+.12),.08),
			axMax=limit(WALL_Z-(z+ez/2),.05),
			axMin=-limit((z-ez/2)+WALL_Z,.05),
			ax=0,axv=0,az=0,azv=0,y=0,vy=0,beat=0,
			off=rng:NextNumber(0,PI*2),
			stiff=rng:NextNumber(60,85),
			gain=rng:NextNumber(.85,1.15),
			active=false,write=false,
		}
		for _,p in ipairs(parts) do
			local rel=ref.CFrame:ToObjectSpace(p.CFrame)
			local ok,c=pcall(function() return p:Clone() end)
			if not ok or not c then
				c=Instance.new("Part")
				c.Color=p.Color
				c.Material=p.Material
			end
			for _,d in ipairs(c:GetDescendants()) do
				if not (d:IsA("DataModelMesh") or d:IsA("Decal") or d:IsA("SurfaceAppearance")) then
					pcall(function() d:Destroy() end)
				end
			end
			for _,d in ipairs(c:GetChildren()) do
				if d:IsA("DataModelMesh") then
					if d:IsA("SpecialMesh") and d.MeshType==Enum.MeshType.FileMesh then
						d.Scale=d.Scale*k
					end
					d.Offset=d.Offset*k
				end
			end
			c.Name="Item"
			setupPart(c)
			c.CastShadow=false
			c.Size=p.Size*k
			local base=itemCF*CFrame.new(rel.Position*k)*rel.Rotation
			local w=Instance.new("Weld")
			w.Part0=root
			w.Part1=c
			w.C0=base
			w.Parent=c
			c.Parent=itemsFolder
			item.parts[#item.parts+1]={w=w,base=base}
		end
		items[#items+1]=item
	end

	local lastSig=nil
	local function refreshItems()
		local tools=getTools()
		local n=#tools
		local sig,missing={},false
		for i=1,n do
			local cnt=#collectParts(tools[i])
			sig[i]={tools[i],cnt}
			if cnt==0 then missing=true end
		end
		if lastSig and #lastSig==n then
			local same=true
			for i=1,n do
				if lastSig[i][1]~=sig[i][1] or lastSig[i][2]~=sig[i][2] then same=false end
			end
			if same then return missing end
		end
		lastSig=sig
		gen=gen+1
		local myGen=gen
		items={}
		itemsFolder:ClearAllChildren()
		local shown={}
		for i=1,n do
			if sig[i][2]>0 then shown[#shown+1]=tools[i] end
		end
		-- раскладка по полу сеткой: до 3 предметов в один ряд, больше — два столбца
		local count=#shown
		local cols=(count>3) and 2 or 1
		local nrows=math.ceil(count/cols)
		local cellD=ITEM_DEPTH/nrows
		for index=1,count do
			local ri=math.floor((index-1)/cols)
			local ci=(index-1)%cols
			local inRow=(ri==nrows-1) and (count-ri*cols) or cols
			local cellW=(INNER_X*2)/inRow
			local cx=-INNER_X+cellW*(ci+.5)
			local z=-ITEM_DEPTH/2+cellD*(ri+.5)
			local tool=shown[index]
			task.spawn(function()
				local ok,err=pcall(addItem,tool,myGen,index,cx,z,cellW,cellD*.92)
				if not ok then
					warn("[Backpack] item error: "..tostring(err))
					notify("Ошибка предмета: "..string.sub(tostring(err),-180))
				end
			end)
		end
		return missing
	end

	---------------- анимация
	local PIVOT=Vector3.new(0,halfH*.7,0)
	local S={
		phase=0,py=0,pyv=0,pp=0,ppv=0,pr=0,prv=0,
		cs=0,csv=0,cf=0,cfv=0,cy=0,cyv=0,walk=0,
		t=0,fx=0,fxv=0,fz=0,fzv=0,vx=0,vxv=0,vz=0,vzv=0,
		air=false,
	}
	local prevV,prevW
	local dirty,dirtyAt,retries=true,0,0
	local function spr(x,v,k,d,dt)
		v=v-(k*x+d*v)*dt
		return x+v*dt,v
	end

	local function apply(dt)
		local roll=math.sin(S.phase)*.03*S.walk
		local pitch=math.sin(S.phase*2+.8)*.012*S.walk
		local bob=math.sin(S.phase*2)*.025*S.walk
		rootWeld.C0=baseCF*CFrame.new(PIVOT)*CFrame.Angles(S.pp+pitch,0,S.pr+roll)*CFrame.new(-PIVOT)*CFrame.new(0,S.py+bob,0)

		local node=ANCHOR
		for j=1,NL do
			local f=.4+.6*(j/NL)
			local dir=CFrame.Angles(S.cf*f,0,S.cs*f):VectorToWorldSpace(Vector3.new(0,-1,0))
			local nxt=node+dir*SEG
			links[j].w.C0=frameAlong((node+nxt)/2,dir)*links[j].rot
			node=nxt
		end
		lanternWeld.C0=CFrame.new(node)*CFrame.Angles(S.cf,0,S.cs)*CFrame.Angles(0,S.cy,0)
		lanternAnim(S.t)
		if antStep then antStep(dt,S.t,S.walk) end

		local walk=S.walk
		-- порывы ветра по листьям
		local gust=math.max(0,math.sin(S.t*.55))^3
		local power=.6+gust*1.3+walk
		for _,l in ipairs(leaves) do
			local s=math.sin(S.t*l.spd-l.ph)
			local c=math.cos(S.t*l.spd*.8-l.ph)
			l.w.C0=l.base*CFrame.Angles((s*.5+.5)*l.amp*power,s*l.amp*.3,c*l.amp*.6)*l.off
		end
		for _,tw in ipairs(twinkles) do
			tw.p.Transparency=.55*(.5+.5*math.sin(S.t*tw.spd+tw.ph))
		end

		local k=.012+.075*walk
		for _,s in ipairs(sways) do
			local ax=s.amp*(S.fx*.9+math.sin(S.t*s.spd+s.ph)*k)
			local az=s.amp*(S.fz*.9+math.cos(S.t*s.spd*.83+s.ph*1.7)*k)
			s.w.C0=CFrame.new(s.pos)*CFrame.Angles(ax,0,az)*s.rot
		end
		for _,v in ipairs(vines) do
			local node2=v.anchor
			local sw=S.t*2.6+v.ph
			for j=1,v.n do
				local ramp=.3+.7*(j/v.n)
				local az=v.out+(S.vz+math.sin(sw-j*.5)*(.03+.14*walk))*ramp
				local ax=(S.vx+math.cos(sw*.8-j*.45)*(.02+.1*walk))*ramp
				local dir=CFrame.Angles(ax,0,az):VectorToWorldSpace(Vector3.new(0,-1,0))
				local nxt=node2+dir*v.seg
				local cfj=frameAlong((node2+nxt)/2,dir)
				v.w[j].C0=cfj
				v.frames[j]=cfj
				node2=nxt
			end
			v.tip.C0=CFrame.new(node2)
			for _,l in ipairs(v.lv) do
				l.w.C0=v.frames[l.j]*l.off
			end
		end
		for _,it in ipairs(items) do
			if it.write then
				local lift=it.hw*math.abs(math.sin(it.az))+it.hd*math.abs(math.sin(it.ax))
				local move=CFrame.new(it.pivot+Vector3.new(0,it.y+lift,0))*CFrame.Angles(it.ax,0,it.az)*CFrame.new(-it.pivot)
				for _,p in ipairs(it.parts) do
					p.w.C0=move*p.base
				end
			end
		end
	end

	local function stepItems(dt,lx,lz,airborne)
		local landed=S.air and not airborne
		S.air=airborne
		lx,lz=clamp(lx,-30,30),clamp(lz,-30,30)
		local run=math.min(S.walk,1)
		for _,it in ipairs(items) do
			local beat=math.floor((S.phase+it.off*.25)/PI)
			if beat~=it.beat then
				it.beat=beat
				if run>.25 and not airborne then
					it.vy=math.max(it.vy,(1.6+.8*(it.gain-.85))*run+.3)
					it.azv=it.azv+((beat%2==0) and 1.4 or -1.4)*it.gain*run
					it.axv=it.axv+math.sin(it.off+beat)*.8*run
				end
			end
			it.azv=it.azv+.09*lx*it.gain
			it.axv=it.axv-.09*lz*it.gain
			it.az,it.azv=spr(it.az,it.azv,it.stiff,6,dt)
			it.ax,it.axv=spr(it.ax,it.axv,it.stiff,6,dt)
			if it.az<it.azMin then
				it.az,it.azv=it.azMin,math.abs(it.azv)*.4
			elseif it.az>it.azMax then
				it.az,it.azv=it.azMax,-math.abs(it.azv)*.4
			end
			if it.ax<it.axMin then
				it.ax,it.axv=it.axMin,math.abs(it.axv)*.4
			elseif it.ax>it.axMax then
				it.ax,it.axv=it.axMax,-math.abs(it.axv)*.4
			end
			if landed then it.vy=math.max(it.vy,2.4*it.gain) end
			if it.y>0 or it.vy>0 then
				it.vy=it.vy-15*dt
				it.y=it.y+it.vy*dt
				if it.y<=0 then
					it.y=0
					it.vy=(it.vy<-.6) and -it.vy*.3 or 0
				elseif it.y>.22 then
					it.y=.22
					it.vy=0
				end
			end
			local active=it.y+math.abs(it.az)+math.abs(it.ax)+math.abs(it.azv)+math.abs(it.axv)+math.abs(it.vy)>.004
			if not active then
				it.y,it.vy,it.az,it.azv,it.ax,it.axv=0,0,0,0,0,0
			end
			it.write=active or it.active
			it.active=active
		end
	end

	apply(0)

	local function step(dt)
		if not (hrp.Parent and torso.Parent and model.Parent) then return end
		dt=math.min(dt,1/20)
		if dirty and os.clock()>=dirtyAt then
			dirty=false
			if refreshItems() and retries<5 then
				retries=retries+1
				dirty=true
				dirtyAt=os.clock()+.6
			end
		end
		local v=hrp.AssemblyLinearVelocity
		local w=hrp.AssemblyAngularVelocity.Y
		local dv=v-(prevV or v)
		local dw=w-(prevW or w)
		prevV,prevW=v,w
		local airborne=hum.FloorMaterial==Enum.Material.Air
		if airborne then dv=dv+Vector3.new(0,Workspace.Gravity*dt,0) end
		local l=torso.CFrame:VectorToObjectSpace(dv)
		local lx,lz=clamp(l.X,-60,60),clamp(l.Z,-60,60)
		local hs=Vector3.new(v.X,0,v.Z).Magnitude
		local target=airborne and .15 or clamp(hs/14,0,1.2)
		S.walk=S.walk+(target-S.walk)*math.min(1,dt*8)
		S.phase=S.phase+dt*(2+hs*.5)
		S.t=S.t+dt
		S.pyv=S.pyv-.035*clamp(dv.Y,-80,80)
		S.ppv=S.ppv-.03*lz
		S.prv=S.prv+.03*lx
		S.csv=S.csv-.14*lx+math.sin(S.phase)*16*S.walk*dt
		S.cfv=S.cfv+.14*lz+math.sin(S.phase*2+1)*7*S.walk*dt
		S.cyv=S.cyv-.32*dw-.05*lx
		S.fzv=S.fzv+.06*lx
		S.fxv=S.fxv-.06*lz
		S.vzv=S.vzv-.12*lx
		S.vxv=S.vxv+.12*lz
		S.py,S.pyv=spr(S.py,S.pyv,170,10,dt)
		S.pp,S.ppv=spr(S.pp,S.ppv,90,7,dt)
		S.pr,S.prv=spr(S.pr,S.prv,90,7,dt)
		S.cs,S.csv=spr(S.cs,S.csv,78,2.2,dt)
		S.cf,S.cfv=spr(S.cf,S.cfv,78,2.2,dt)
		S.cy,S.cyv=spr(S.cy,S.cyv,55,1.8,dt)
		S.fx,S.fxv=spr(S.fx,S.fxv,55,3.4,dt)
		S.fz,S.fzv=spr(S.fz,S.fzv,55,3.4,dt)
		S.vx,S.vxv=spr(S.vx,S.vxv,60,2.8,dt)
		S.vz,S.vzv=spr(S.vz,S.vzv,60,2.8,dt)
		stepItems(dt,l.X,l.Z,airborne)
		S.py=clamp(S.py,-.25,.25)
		S.pp=clamp(S.pp,-.2,.2)
		S.pr=clamp(S.pr,-.2,.2)
		if S.cs<-.12 then S.cs=-.12; S.csv=math.abs(S.csv)*.3 end
		if S.cs>1.0 then S.cs=1.0; S.csv=-math.abs(S.csv)*.3 end
		S.cf=clamp(S.cf,-.9,.9)
		S.cy=clamp(S.cy,-.5,.5)
		S.fx=clamp(S.fx,-.55,.55)
		S.fz=clamp(S.fz,-.55,.55)
		S.vx=clamp(S.vx,-.7,.7)
		S.vz=clamp(S.vz,-.7,.7)
		apply(dt)
	end

	local pack={}
	pack.step=step
	function pack.dirty()
		dirty=true
		dirtyAt=os.clock()+CFG.REFRESH_DELAY
		retries=0
	end
	function pack.destroy()
		gen=gen+1
		items={}
		pcall(function() model:Destroy() end)
	end
	model.Parent=character
	return pack
end

------------------------------------------------------------------ запуск
local active=nil
local token=0
local globalConns={}

local function destroyActive()
	if active then
		for _,c in ipairs(active.conns) do c:Disconnect() end
		active.pack.destroy()
		active=nil
	end
	local ch=player.Character
	if ch then
		for _,c in ipairs(ch:GetChildren()) do
			if c.Name==MODEL_NAME then c:Destroy() end
		end
	end
end

local function attach(char)
	token=token+1
	local my=token
	destroyActive()
	local hum=char:WaitForChild("Humanoid",15)
	local hrp=char:WaitForChild("HumanoidRootPart",15)
	if my~=token then return end
	if not hum or not hrp then
		notify("Ошибка: не найден Humanoid или HumanoidRootPart")
		return
	end
	local torso
	for _=1,60 do
		torso=char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		if torso then break end
		task.wait(.1)
	end
	if my~=token then return end
	if not torso then
		notify("Ошибка: не найден торс персонажа")
		return
	end
	local ok,pack=pcall(buildPack,char,torso,hum,hrp)
	if not ok then
		warn("[Backpack] build error: "..tostring(pack))
		notify("Ошибка: "..string.sub(tostring(pack),-180))
		return
	end
	local conns={}
	conns[#conns+1]=RunService.RenderStepped:Connect(pack.step)
	local function onItem(c)
		if c:IsA("Tool") then pack.dirty() end
	end
	local function bind(bp)
		conns[#conns+1]=bp.ChildAdded:Connect(onItem)
		conns[#conns+1]=bp.ChildRemoved:Connect(onItem)
	end
	local bp=player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack",10)
	if my~=token then
		for _,c in ipairs(conns) do c:Disconnect() end
		pack.destroy()
		return
	end
	if bp then bind(bp) end
	conns[#conns+1]=player.ChildAdded:Connect(function(c)
		if c:IsA("Backpack") then
			bind(c)
			pack.dirty()
		end
	end)
	pack.dirty()
	active={pack=pack,conns=conns}
end

globalConns[#globalConns+1]=player.CharacterAdded:Connect(function(char)
	task.spawn(attach,char)
end)
globalConns[#globalConns+1]=player.CharacterRemoving:Connect(function()
	token=token+1
	destroyActive()
end)
ENV.__RickBackpackCleanup=function()
	token=token+1
	for _,c in ipairs(globalConns) do c:Disconnect() end
	globalConns={}
	destroyActive()
end
if player.Character then task.spawn(attach,player.Character) end
