"""Robust relative camera and sparse structure estimation for the Drift City clip."""
import numpy as np
from scipy.spatial.transform import Rotation as Rot
from scipy.optimize import least_squares
from scipy.sparse import coo_matrix, csr_matrix, diags, vstack
from scipy.sparse.linalg import spsolve

# Local camera model estimated on the first window. u,v measured from picture
# centre in half-width units. Coefficients can absorb digital stretching.


def mat(intr,ab):
    f,aspect,k,k2,m,b,c=intr
    u,v=((ab-[432,243])/432).T
    r2=u*u+v*v
    y=np.stack([u*(1+m*u*u+b*v*v),v*aspect*(1+c*v*v),f*(1-k*r2-k2*r2*r2)],axis=-1)
    return y/np.linalg.norm(y,axis=-1,keepdims=True)


def pairs_from_tracks(data, step=9):
    t,i,x,y,*_=data.T
    ok=(y<236)|(np.abs(x-432)>226)
    by=[(a[:,1].astype(int),a[:,2:4]) for a in np.split(data[ok],np.where(np.diff(t[ok]))[0]+1)]
    pairs=[]
    for a,b in zip(by[::step],by[step::step]):
        _,p,q=np.intersect1d(a[0],b[0],return_indices=True,assume_unique=True)
        pairs.append(np.array([a[1][p],b[1][q]]))
    return pairs


def relative_pose(a,b,rough=False):
    """Robust epipolar fit. Magnitude of forward translation fixes the pair gauge."""
    def err(x):
        rotation = Rot.from_rotvec(x[:3]).as_matrix()
        normals = np.cross([x[3], x[4], 1.0], a)
        residual = (normals * (b @ rotation.T)).sum(1) / (np.linalg.norm(normals, axis=1) + 1e-5)
        if rough:
            return np.r_[residual*360, x[3]*3, (x[4]+.25)*8]
        return np.r_[residual*360, x[3]*4, (x[4]+.36)*10]
    x = np.array([0,0,0,0,-.25 if rough else -.36])
    for scale in [6.,1.4 if rough else 1.]:
        x = least_squares(err,x,loss='soft_l1',f_scale=scale,max_nfev=12 if rough else 18).x
    return x


def calibration(pairs,nsteps=28):
    """Fit common lens and per-pair motion with symmetric image gradients."""
    settings=[.85,1,.12,0,0,0,0]
    ids=np.repeat(np.arange(len(pairs)),[x.shape[1] for x in pairs])
    pts=np.concatenate(pairs,axis=1)
    groups=np.r_[0,np.cumsum([x.shape[1] for x in pairs])]
    def group_sum(x):
        return np.add.reduceat(x,groups[:-1],axis=0)
    def rays(ab,intr):
        f,aspect,k,k2,m,b,c=intr
        u,v=(ab-[432,243]).transpose(2,0,1)/432
        r2=u*u+v*v
        return np.stack([u*(1+m*u*u+b*v*v),v*aspect*(1+c*v*v),f*(1-k*r2-k2*r2*r2)],axis=-1)
    def err(intr,x):
        a,b=rays(pts,intr)
        rot=Rot.from_rotvec(x[:,:3]).as_matrix()
        n=np.cross(np.c_[x[:,3:],np.ones(len(x))][ids],a)
        e=np.einsum('ij,ijk,ik->i',n,rot[ids],b)
        scale=0.
        for v in (np.array([.01,0]),np.array([0,.01])):
            da,db=(rays(pts+v,intr)-[a,b])/.01
            scale+=(np.einsum('ij,ijk,ik->i',n,rot[ids],db)**2+np.einsum('ij,ijk,ik->i',np.cross(np.c_[x[:,3:],np.ones(len(x))][ids],da),rot[ids],b)**2)
        return e/(np.sqrt(scale*.5)+1e-8)
    intr=np.array(settings,dtype=float)
    x=np.array([relative_pose(*[mat(intr,p) for p in q], rough=True) for q in pairs])
    step=1e-6;reg=np.array([10,140,18,40,45,90,90])
    for i in range(nsteps):
        e=err(intr,x)
        s=max(.8,2.4*.80**i)
        w=1/np.sqrt(1+(e/s)**2)
        jac=np.array([(err(intr+v*step,x)-e)/step for v in np.eye(len(intr))]+[(err(intr,x+v*step)-e)/step for v in np.eye(5)]).T
        J=group_sum((jac*w[:,None])[:,:,None]*jac[:,None,:])
        B=group_sum((-w*e)[:,None]*jac)
        J[:,-2,-2]+=30;B[:,-2]-=30*x[:,3]
        J[:,-1,-1]+=70;B[:,-1]-=70*(x[:,4]+.28)
        cross=J[:,:-5,-5:]
        inv=np.linalg.inv(J[:,-5:,-5:])
        op=cross@inv
        H=(J[:,:-5,:-5]-op@cross.transpose(0,2,1)).sum(0)
        g=(B[:,:-5]-np.einsum('ijk,ik->ij',op,B[:,-5:])).sum(0)
        di=np.linalg.solve(H+np.diag(reg**2),g-reg**2*(intr-[.78,1,.16,0,0,0,0]))
        dx=np.einsum('ijk,ik->ij',inv,B[:,-5:]-np.einsum('ijk,j->ik',cross,di))
        alpha=min(1,.05/(np.max(np.abs(di))+.00001))
        intr+=di*alpha
        x+=dx*alpha

    return intr


def integrate(x):
    r=[np.eye(3)]
    for a in x:r.append(r[-1]@Rot.from_rotvec(a[:3]).as_matrix())
    r=np.array(r)
    t=np.c_[x[:,3:],np.ones(len(x))]
    t=np.einsum('ijk,ik->ij',r[:-1],t)
    t/=np.linalg.norm(t,axis=1,keepdims=True)
    # find average down
    _,_,vt=np.linalg.svd(t,full_matrices=False)
    v=vt[2]*np.sign(vt[2,1])
    right=np.cross(v,r[12,:,2]);right/=np.linalg.norm(right)
    M=np.array([right, v,np.cross(right,v)])
    r=M@r;t=t@M.T
    return r,t

I=np.eye(3)


def skew(v):
    a,b,c=v.T
    z=a*0.
    return np.stack([z,-c,b,c,z,-a,-b,a,z],axis=1).reshape(-1,3,3)


def batch(M,v):
    return np.einsum('nij,nj->ni',M,v)


def mul(M,N):
    return np.einsum('nij,njk->nik',M,N)


def initial_geometry(z,x,step=9):
    valid=((z[:,3]<238)|(abs(z[:,2]-432)>222))&(z[:,0]%step==0)
    z=z[valid]
    i=z[:,1].astype(int)
    z=z[np.bincount(i)[i]>=3]
    F=(z[:,0]/step).astype(int)
    _,A=np.unique(z[:,1],return_inverse=True)
    R,t=integrate(x)
    C=np.r_[np.zeros((1,3)),np.cumsum(t,axis=0)]
    return z,F,A,R,C


def triangulate(F,A,B,C):
    P=I[None]-B[:,:,None]*B[:,None,:]
    return batch(np.linalg.inv(accum(A,P)+1e-6*I),accum(A,batch(P,C[F])))


def accum(key,values):
    return np.array([np.bincount(key,weights=row) for row in values.reshape(len(key),-1).T]).T.reshape((-1,)+values.shape[1:])


def block(x,row,col,m,n):
    d,e=x.shape[-2:]
    return coo_matrix((x.ravel(),(np.broadcast_to((row[:,None,None]*d+np.arange(d)[None,:,None]),x.shape).ravel(),np.broadcast_to((col[:,None,None]*e+np.arange(e)[None,None,:]),x.shape).ravel())),shape=(m*d,n*e)).tocsr()


def bundle(data, motion, intr, tie=None, step_weight=400):
    """Eliminate points with a Schur complement, then update cameras and intrinsics.
    Save the free run separately from the soft second sighting of the stripe.
    """
    z,F,A,R,C=initial_geometry(data,motion)
    intr = intr.copy()  # Each pass and each constraint set starts with the same lens.
    steps=30
    B=mat(intr,z[:,2:4])
    P=triangulate(F,A,batch(R[F],B),C)
    N=len(P);M=len(R); ii=np.arange(M);jj=np.arange(N)
    Z=np.bincount(A)
    intr0=intr.copy()
    def linear(intr):
        B=mat(intr,z[:,2:4])
        dx=mat(intr,z[:,2:4]+[.1,0])-B
        dy=mat(intr,z[:,2:4]+[0,.1])-B
        # residual in approx pixels
        S=np.stack([dx,dy],axis=1)*10
        return B,mul(np.linalg.inv(mul(S,S.transpose(0,2,1))),S)
    B,L=linear(intr)
    # Second differences on camera centres, plus scale regularisation.
    D=diags([1.,-2.,1.],[0,1,2],shape=(M-2,M)).tocsr()
    E=diags([-1.,1.],[0,1],shape=(M-1,M)).tocsr()
    G=np.kron((D.T@D).toarray(),np.diag([0.,0,0,1,1,1]))
    K=np.kron((E.T@E).toarray(),np.diag([0.,0,0,1,1,1]))
    for k in range(steps):
        Rt=R.transpose(0,2,1)[F]
        v=P[A]-C[F];q=batch(Rt,v)
        d=np.einsum('ij,ij->i',q,B)
        e=batch(L,q)/np.maximum(.5,d)[:,None]
        ss=np.sum(e*e,axis=1)
        scale=max(1.2,5*(.88**k))
        # Robust loss with gradual rejection
        w=(1/(1+ss/(scale**2)))**.65
        w[d<=.4]=0
        # clamp unreliable tracks
        w*=np.minimum(1,5/np.sqrt(accum(A,np.minimum(ss,900))/Z+1)[A]+.12)
        wr=np.sqrt(w)
        J=mul((L-e[:,:,None]*B[:,None,:])/np.maximum(.5,d)[:,None,None],Rt)
        J*=wr[:,None,None]
        Jp=J.transpose(0,2,1)
        Jc=np.concatenate([mul(J,skew(v)),-J],axis=2).transpose(0,2,1)
        err=-e*wr[:,None]
        # common ray calibration
        Ji=-np.stack([batch(L,(mat(intr+ax*.00001,z[:,2:4])-B))*1e5 for ax in np.eye(7)],axis=1)*wr[:,None,None]
        Jc=np.concatenate([Jc,Ji],axis=1)
        H=mul(Jc,Jc.transpose(0,2,1))
        g=batch(Jc,err)
        lam=1.e-2 if k<6 else .0005
        X=np.linalg.inv(accum(A,mul(Jp,J))+I*lam)
        u=accum(A,batch(Jp,err))
        h=accum(F,H)
        gg=accum(F,g)
        cross=mul(Jc,J)
        Cs=block(cross[:,:6],F,A,M,N)
        Xs=block(X,jj,jj,N,N)
        s=6*M
        m=s+7
        Hc=np.zeros((m,m));gc=np.zeros(m)
        Hc[:s,:s]=block(h[:,:6,:6],ii,ii,M,M).toarray()
        gc[:s]=gg[:,:6].ravel()
        Cs=vstack([Cs,csr_matrix(accum(A,cross[:,6:]).transpose(1,0,2).reshape(7,-1))]).tocsr()
        Hc[:s,s:]=h[:,:6,6:].reshape(s,7)
        Hc[s:,:s]=Hc[:s,s:].T
        reg=np.array([1000.,1500.,600.,900.,900.,900.,900.])**2
        Hc[s:,s:]=h[:,6:,6:].sum(axis=0)+np.diag(reg)
        gc[s:]=gg[:,6:].sum(axis=0)+reg*(intr0-intr)
        T=Cs@Xs
        Hc-=(T@Cs.T).toarray()
        gc-=T@u.ravel()
        # Motion regularisation and relative step-size gauge.
        U=np.c_[np.zeros((M,3)),C]
        reg=G*(2000 if k<6 else 3200)+K*1.0
        gc[:s]-=reg@U.ravel()
        Hc[:s,:s]+=reg
        pri=3000 if k<6 else step_weight
        delta=np.diff(C,axis=0)
        dist=np.linalg.norm(delta,axis=1)
        tang=delta/dist[:,None]
        deriv=np.zeros((M-1,m))
        for inc in [0,1]:
            deriv[ii[:-1,None],((ii[:-1]+inc)*6+3)[:,None]+np.arange(3)[None,:]]=(inc*2-1)*tang
        Hc+=pri*(deriv.T@deriv)
        gc+=pri*(deriv.T@(1-dist))
        # A camera approaching the same stripe can shift relative to the prior lap.
        # Use a soft spatial tie, never force a seam or a turn.
        a,b=tie or (0,1)
        w0=min(1,k/10) if tie else 0
        # weight in pixels per relative length
        H=np.zeros((3,m))
        H[:,6*a+3:6*a+6]=-I
        H[:,6*b+3:6*b+6]=I
        Hc+=w0*1100*H.T@H
        gc-=w0*1100*(H.T@(C[b]-C[a]))
        # Similar view of the same shutters, small change in yaw, pitch and roll allowed.
        H=np.zeros((3,m))
        H[:,6*a:6*a+3]=-I
        H[:,6*b:6*b+3]=I
        Hc+=w0*28000*H.T@H
        gc-=w0*28000*(H.T@Rot.from_matrix(R[b]@R[a].T).as_rotvec())
        # Fix world gauge
        Hc[:6,:6]+=np.eye(6)*1e9
        Hc+=np.eye(m)*np.r_[np.tile([1e6,1e6,1e6,10,10,10],M),np.ones(m-s)*1e5][None,:]*lam
        dc=spsolve(csr_matrix(Hc),gc)
        dp=batch(X,(u.ravel()-Cs.T@dc).reshape(-1,3))
        h=dc[:s].reshape(M,6)
        fac=min(.7,.04/(np.max(abs(h[:,:3]))+1e-10))
        P+=fac*dp
        C+=fac*h[:,3:]
        R=Rot.from_rotvec(fac*h[:,:3]).as_matrix()@R
        intr+=fac*dc[s:]
        B,L=linear(intr)
    q = batch(R.transpose(0,2,1)[F], P[A] - C[F])
    depth = np.einsum('ij,ij->i',q,B)
    error = batch(L,q) / np.maximum(.5,depth)[:,None]
    ss = (error**2).sum(axis=1)
    return dict(intr=intr,R=R,C=C,P=P,z=z,F=F,A=A,ss=ss)
