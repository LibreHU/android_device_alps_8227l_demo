/* bootmenu - menu de demarrage JCAC10003 / AC8227L : TWRP / Android / Fastboot, demarrage auto d'Android.
 *
 * Derive du menu UJC201 / AC8257 (android_device_alps_ac8257_demo, branche twrp, tools/bootmenu/bootmenu.c).
 * Installe comme /init dans le ramdisk du boot.img (tools/bootmenu/mkboot.py) ; le vrai init du ramdisk stock
 * est garde en /init.stock.
 *  - Android 8.1 du stock : racine complete dans le ramdisk (pas de system-as-root). Android = renommer
 *    /init.stock en /init (le menu s'efface lui-meme du rootfs) puis l'executer : init, ueventd et watchdogd
 *    (liens vers ../init) et le contexte SELinux de /init restent ceux du stock ;
 *  - ecran fb0 1024x600 sans rotation ; tactile mtk-tpd (GT9xx) ; cartes empilees : seul Y compte (un axe X
 *    inverse, comme sur certaines dalles Jancar, ne change rien) ;
 *  - TWRP : commande "boot-recovery" dans MISC puis redemarrage simple ; Fastboot : "bootonce-bootloader" dans
 *    MISC (lu seulement par le LK modifie, voir LK-UNLOCK.md du vault / docs/LK.md du noyau). Pas de
 *    reboot(RESTART2, "recovery"/"bootloader") : le noyau stock poserait alors un drapeau RTC que le LK 21R7
 *    ignore (fastboot) ou ne remet jamais a zero (recovery : recovery a chaque demarrage) ;
 *  - avant de lancer Android, une commande "boot-recovery" / "bootonce-bootloader" restee dans MISC est effacee
 *    (LK qui a demarre BOOTIMG quand meme : "fastboot continue", LK stock qui ignore bootonce-bootloader) ;
 *  - toute erreur d'affichage -> Android directement ; sans action : Android au bout de AUTOBOOT_S secondes.
 *
 * Modes :  /init (PID 1, boot normal) ; bootmenu --test (dans TWRP : affiche et reagit, Android = quitter).
 * Autonome (pas de libc) : appels systeme ARM EABI directs. */
#include "ui_data.h"
typedef unsigned long long u64; typedef long long s64; typedef unsigned short u16; typedef short s16;
typedef int s32; typedef unsigned int u32; typedef unsigned char u8; typedef long sl;

static sl sys6(sl n,sl a,sl b,sl c,sl d,sl e,sl f){
 register sl r7 asm("r7")=n,r0 asm("r0")=a,r1 asm("r1")=b,r2 asm("r2")=c,r3 asm("r3")=d,r4 asm("r4")=e,r5 asm("r5")=f;
 asm volatile("svc 0":"+r"(r0):"r"(r7),"r"(r1),"r"(r2),"r"(r3),"r"(r4),"r"(r5):"memory");return r0;}
#define sys(n,a,b,c,d) sys6(n,(sl)(a),(sl)(b),(sl)(c),(sl)(d),0,0)
void*memset(void*d,int c,unsigned int n){volatile unsigned char*p=d;while(n--)*p++=(unsigned char)c;return d;}
void*memcpy(void*d,const void*s,unsigned int n){volatile unsigned char*p=d;const unsigned char*q=s;while(n--)*p++=*q++;return d;}
/* numeros ARM EABI (arch/arm/include/uapi/asm/unistd.h) */
enum{SYS_exit=1,SYS_read=3,SYS_write=4,SYS_close=6,SYS_execve=11,SYS_getpid=20,SYS_sync=36,SYS_rename=38,SYS_fsync=118,
 SYS_ioctl=54,SYS_umount2=52,SYS_reboot=88,SYS_munmap=91,SYS_nanosleep=162,SYS_mmap2=192,SYS_clock_gettime=263,
 SYS_openat=322,SYS_mkdirat=323,SYS_mknodat=324,SYS_ppoll=336,SYS_mount=21};
#define AT_FDCWD -100
#define O_RDONLY 0
#define O_WRONLY 1
#define O_RDWR 2
#define O_NONBLOCK 04000
#define O_CLOEXEC 02000000

static int op(const char*p,int f){return (int)sys(SYS_openat,AT_FDCWD,p,f,0644);}
static void cl(int fd){if(fd>=0)sys(SYS_close,fd,0,0,0);}
static void msleep(int ms){sl ts[2]={ms/1000,(ms%1000)*1000000L};sys(SYS_nanosleep,ts,0,0,0);}
static s64 now_ms(void){sl ts[2];sys(SYS_clock_gettime,1/*MONOTONIC*/,ts,0,0);return (s64)ts[0]*1000+ts[1]/1000000;}
static int slen(const char*s){int n=0;while(s[n])n++;return n;}
static int streq(const char*a,const char*b){while(*a&&*a==*b){a++;b++;}return *a==*b;}
static int atoi_(const char*s){int n=0,g=1;if(*s=='-'){g=-1;s++;}while(*s>='0'&&*s<='9')n=n*10+(*s++-'0');return n*g;}
static char*pstr(char*o,const char*s){while(*s)*o++=*s++;*o=0;return o;}
static char*pnum(char*o,int v){char t[16];int k=0;if(v<0){*o++='-';v=-v;}do{t[k++]='0'+v%10;v/=10;}while(v);while(k)*o++=t[--k];*o=0;return o;}
static int rdfile(const char*p,char*b,int n){int fd=op(p,O_RDONLY);if(fd<0)return -1;sl r=sys(SYS_read,fd,b,n-1,0);cl(fd);if(r<0)r=0;b[r]=0;
 while(r>0&&(b[r-1]=='\n'||b[r-1]==' '))b[--r]=0;return (int)r;}
static void wrfile(const char*p,const char*s){int fd=op(p,O_WRONLY);if(fd>=0){sys(SYS_write,fd,s,slen(s),0);cl(fd);}}

static int kmsg=-1,testmode=0;
static void klog(const char*a,const char*b){char m[256],*o=pstr(m,"<6>bootmenu: ");o=pstr(o,a);if(b)o=pstr(o,b);*o++='\n';*o=0;
 if(kmsg>=0)sys(SYS_write,kmsg,m,o-m,0);if(testmode)sys(SYS_write,1,m+3,o-m-3,0);}
static void klogn(const char*a,int v){char t[16];pnum(t,v);klog(a,t);}

static u32 mkdev(u32 ma,u32 mi){return (mi&0xff)|(ma<<8)|((mi&~0xffu)<<12);}
static int mknode(const char*sysdev,const char*node,u32 type){char b[32];if(rdfile(sysdev,b,sizeof b)<=0)return -1;
 int ma=atoi_(b),i=0;while(b[i]&&b[i]!=':')i++;if(!b[i])return -1;int mi=atoi_(b+i+1);
 sl r=sys(SYS_mknodat,AT_FDCWD,node,type|0600,mkdev(ma,mi));return r==0||r==-17/*EEXIST*/?0:-1;}

/* ------------------------------------------------------------------ affichage */
static u32 lb[UI_W*UI_H];                 /* ecran 0x00RRGGBB */
static u8*fbm;static u32 fbsz;static int fbfd=-1;
static u32 var[40];                        /* struct fb_var_screeninfo (160 octets) */
static u32 stride,xres,yres,bpp,page,npages;
/* dalle MIPI portrait (720x1280, 800x1280 : JAC_8229C2, comme l UJC201) montee en paysage : fb tourne de 90 degres
   sens horaire (logo stock) ; l interface 1024x600 est centree dans l ecran paysage (offx, offy) */
static u32 rot,offx,offy;
#define V_XRES 0
#define V_YRES 1
#define V_YRES_VIRT 3
#define V_YOFF 5
#define V_BPP 6
#define V_ROFF 8
#define V_GOFF 11
#define V_BOFF 14
#define V_TOFF 17
#define V_TLEN 18

static void blit(int id){const struct spr*s=&ui_spr[id];const u32*r=ui_rle+s->off;u32 n=s->n,x=0;
 u32*row=lb+s->y*UI_W+s->x;
 for(u32 i=0;i<n;i++){u32 c=r[i]&0xffffff,k=(r[i]>>24)+1;
  while(k--){row[x]=c;if(++x==(u32)s->w){x=0;row+=UI_W;}}}}
static void fillrect(int x,int y,int w,int h,u32 c){for(int j=y;j<y+h;j++)for(int i=x;i<x+w;i++)lb[j*UI_W+i]=c;}

static u32 px_r,px_g,px_b,px_a;
static void px_setup(void){px_r=var[V_ROFF];px_g=var[V_GOFF];px_b=var[V_BOFF];
 if(var[V_TLEN])px_a=var[V_TOFF];else{u32 used=(1u<<px_r)|(1u<<px_g)|(1u<<px_b);px_a=32;
  for(u32 o=0;o<32;o+=8)if(!(used&(1u<<o))){px_a=o;break;}}}
static u32 cvt32(u32 c){u32 v=((c>>16)&0xff)<<px_r|((c>>8)&0xff)<<px_g|(c&0xff)<<px_b;if(px_a<32)v|=0xffu<<px_a;return v;}
static u16 cvt16(u32 c){return (u16)(((c>>19)&0x1f)<<11|((c>>10)&0x3f)<<5|((c>>3)&0x1f));}
static void present_rot(u8*base){u32 bg=lb[0];      /* fb(x,y) affiche l ecran paysage (X=y, Y=xres-1-x) */
 for(u32 yy=0;yy<yres;yy++){int ux=(int)yy-(int)offx;int in=ux>=0&&ux<UI_W;
  if(bpp==32){u32*d=(u32*)(base+yy*stride);u32 b=cvt32(bg);
   for(u32 xx=0;xx<xres;xx++){int uy=(int)(xres-1-xx)-(int)offy;
    d[xx]=(in&&uy>=0&&uy<UI_H)?cvt32(lb[uy*UI_W+ux]):b;}}
  else{u16*d=(u16*)(base+yy*stride);u16 b=cvt16(bg);
   for(u32 xx=0;xx<xres;xx++){int uy=(int)(xres-1-xx)-(int)offy;
    d[xx]=(in&&uy>=0&&uy<UI_H)?cvt16(lb[uy*UI_W+ux]):b;}}}}
static void present_to(u8*base){
 if(rot){present_rot(base);return;}
 for(u32 y=0;y<UI_H&&y<yres;y++){const u32*s=lb+y*UI_W;
  if(bpp==32){u32*d=(u32*)(base+y*stride);
   for(u32 x=0;x<UI_W&&x<xres;x++){u32 c=s[x],v=((c>>16)&0xff)<<px_r|((c>>8)&0xff)<<px_g|(c&0xff)<<px_b;
    if(px_a<32)v|=0xffu<<px_a;d[x]=v;}}
  else{u16*d=(u16*)(base+y*stride);                                /* RGB565 */
   for(u32 x=0;x<UI_W&&x<xres;x++){u32 c=s[x];d[x]=(u16)(((c>>19)&0x1f)<<11|((c>>10)&0x3f)<<5|((c>>3)&0x1f));}}}}
static void present(void){
 if(!fbm)return;
 u32 pg=npages>=2?(page+1)%npages:0;
 present_to(fbm+pg*yres*stride);
 var[V_YOFF]=pg*yres;
 if(sys(SYS_ioctl,fbfd,0x4606/*FBIOPAN_DISPLAY*/,var,0)<0)sys(SYS_ioctl,fbfd,0x4601/*FBIOPUT_VSCREENINFO*/,var,0);
 page=pg;}

static int fb_open(void){
 const char*c[]={"/dev/graphics/fb0","/dev/fb0",0};
 for(int i=0;c[i]&&fbfd<0;i++)fbfd=op(c[i],O_RDWR|O_CLOEXEC);
 if(fbfd<0){const char*n=testmode?"/tmp/bm_fb0":"/dev/fb0";
  for(int t=0;t<60&&mknode("/sys/class/graphics/fb0/dev",n,0020000)<0;t++)msleep(50);
  fbfd=op(n,O_RDWR|O_CLOEXEC);}
 if(fbfd<0){klog("fb0 introuvable",0);return -1;}
 u8 fix[68];
 if(sys(SYS_ioctl,fbfd,0x4600,var,0)<0||sys(SYS_ioctl,fbfd,0x4602,fix,0)<0){klog("ioctl fb echec",0);return -1;}
 stride=*(u32*)(fix+44);xres=var[V_XRES];yres=var[V_YRES];bpp=var[V_BPP]; /* fb_fix_screeninfo.line_length (ARM32) */
 npages=yres?var[V_YRES_VIRT]/yres:1;if(npages<1)npages=1;if(npages>3)npages=3;
 page=yres?var[V_YOFF]/yres:0;if(page>=npages)page=0;
 if((bpp==32||bpp==16)&&stride&&xres<UI_W&&yres>=UI_W&&xres>=UI_H){rot=1;offx=(yres-UI_W)/2;offy=(xres-UI_H)/2;
  klogn("fb portrait, menu tourne, xres=",(int)xres);}
 else if((bpp!=32&&bpp!=16)||!stride||xres<UI_W||yres<UI_H){klogn("format fb non gere, xres=",(int)xres);return -1;}
 fbsz=stride*yres*npages;
 sl m=sys6(SYS_mmap2,0,fbsz,3/*RW*/,1/*SHARED*/,fbfd,0);
 if(m<0&&m>-4096){klog("mmap fb echec",0);return -1;}
 fbm=(u8*)m;px_setup();
 klogn("fb ok, pages=",(int)npages);return 0;}

/* ------------------------------------------------------------------ tactile */
struct ev{sl sec,usec;u16 type,code;s32 value;};
static int tp_open(int tries,int quiet){
 char p[64],nm[64];
 for(int t=0;t<tries;t++){
  for(int i=0;i<16;i++){
   char*o=pstr(p,"/sys/class/input/event");o=pnum(o,i);pstr(o,"/device/name");
   if(rdfile(p,nm,sizeof nm)<=0||!streq(nm,"mtk-tpd"))continue;
   char d[40];o=pstr(d,"/dev/input/event");pnum(o,i);
   int fd=op(d,O_RDONLY|O_NONBLOCK|O_CLOEXEC);
   if(fd<0){o=pstr(p,"/sys/class/input/event");o=pnum(o,i);pstr(o,"/dev");
    char n[40];o=pstr(n,testmode?"/tmp/bm_ev":"/dev/input/event");pnum(o,i);
    if(mknode(p,n,0020000)==0)fd=op(n,O_RDONLY|O_NONBLOCK|O_CLOEXEC);}
   if(fd>=0){klog("tactile : ",d);return fd;}}
  if(t+1<tries)msleep(40);}
 if(!quiet)klog("mtk-tpd pas encore la, recherche continue",0);return -1;}

/* ------------------------------------------------------------------ MISC (bootloader message) */
#define BCB_CMD 32	/* struct bootloader_message.command */
static int has_line(const char*b,const char*l){	/* une ligne de b vaut exactement l */
 while(*b){const char*q=l,*p=b;while(*q&&*p==*q){p++;q++;}if(!*q&&(*p=='\n'||!*p))return 1;
  while(*b&&*b!='\n')b++;if(*b)b++;}
 return 0;}
static int misc_open(void){	/* partition GPT "MISC" de mmcblk0 (nom en majuscules sur ces unites) */
 char p[64],b[256];
 for(int t=0;t<30;t++){
  for(int i=1;i<64;i++){
   char*o=pstr(p,"/sys/class/block/mmcblk0p");o=pnum(o,i);pstr(o,"/uevent");
   if(rdfile(p,b,sizeof b)<=0||!has_line(b,"PARTNAME=MISC"))continue;
   o=pstr(p,"/sys/class/block/mmcblk0p");o=pnum(o,i);pstr(o,"/dev");
   const char*n=testmode?"/tmp/bm_misc":"/dev/bm_misc";
   if(mknode(p,n,0060000/*S_IFBLK*/)<0){klog("MISC : mknod echec",0);return -1;}
   return op(n,O_RDWR|O_CLOEXEC);}
  msleep(100);}
 klog("MISC introuvable",0);return -1;}
static int misc_cmd(const char*cmd){	/* ecrit la commande (cmd vide = effacer) */
 char c[BCB_CMD];memset(c,0,sizeof c);for(int i=0;cmd[i]&&i<BCB_CMD-1;i++)c[i]=cmd[i];
 int fd=misc_open();if(fd<0)return -1;
 sl r=sys(SYS_write,fd,c,BCB_CMD,0);sys(SYS_fsync,fd,0,0,0);cl(fd);
 klog(r==BCB_CMD?"MISC : ":"MISC : ecriture echec ",cmd[0]?cmd:"(efface)");return r==BCB_CMD?0:-1;}
static void misc_clear_stale(void){	/* PID 1 : commande restee alors que le LK a demarre BOOTIMG */
 char c[BCB_CMD];int fd=misc_open();if(fd<0)return;
 sl r=sys(SYS_read,fd,c,BCB_CMD,0);cl(fd);if(r!=BCB_CMD)return;
 c[BCB_CMD-1]=0;
 if(streq(c,"boot-recovery")||streq(c,"bootonce-bootloader")){klog("MISC : commande restee : ",c);misc_cmd("");}}

/* ------------------------------------------------------------------ actions */
enum{A_NONE=-1,A_TWRP=0,A_ANDROID=1,A_FASTBOOT=2};
static void do_reboot(const char*cmd){	/* cmd : commande MISC, ou 0 = redemarrage normal */
 if(cmd)misc_cmd(cmd);
 klog("reboot ",cmd?cmd:"");sys(SYS_sync,0,0,0,0);msleep(100);
 sys(SYS_reboot,0xfee1dead,672274793,0x01234567/*RESTART*/,0);
 for(;;)msleep(1000);}

static char**g_argv,**g_envp;
static void boot_android(void){
 if(testmode){klog("test : Android choisi (rien d'autre hors PID 1)",0);sys(SYS_exit,0,0,0,0);}
 if(fbm)sys(SYS_munmap,fbm,fbsz,0,0);
 cl(fbfd);
 misc_clear_stale();		/* apres l'affichage du menu : l'eMMC est la, pas d'attente ajoutee */
 klog("init stock",0);
 cl(kmsg);kmsg=-1;
 sys(SYS_umount2,"/dev",2/*MNT_DETACH*/,0,0);
 sys(SYS_umount2,"/sys",2,0,0);
 sys(SYS_umount2,"/proc",2,0,0);
 /* le vrai init reprend sa place : sa 2e etape, ueventd et watchdogd passent par /init */
 sys(SYS_rename,"/init.stock","/init",0,0);
 char*av[]={"/init",0};
 sys(SYS_execve,"/init",av,g_envp,0);
 do_reboot("boot-recovery");}

/* ------------------------------------------------------------------ interface */
static int pressed=-1,msg=0,paused=0,dirty=1;static s64 t0,tlast;
static void draw(s64 now){
 blit(SPR_BASE);
 if(pressed>=0)blit(SPR_CARD0_P+pressed);
 if(!paused&&msg<AUTOBOOT_S){int e=(int)(now-t0);if(e<0)e=0;if(e>AUTOBOOT_S*1000)e=AUTOBOOT_S*1000;
  int w=PROG_W*e/(AUTOBOOT_S*1000);fillrect(PROG_X,PROG_Y,w,PROG_H,COL_ACC);}  /* pas de division 64 bits (pas de libgcc) */
 else if(msg==MSG_BOOTING)fillrect(PROG_X,PROG_Y,PROG_W,PROG_H,COL_ACC);
 blit(SPR_MSG0+msg);
 present();}

static int card_at(int y){for(int i=0;i<3;i++)if(y>=card_y[i]&&y<card_y[i]+CARD_H)return i;return -1;}

static void choose(int a){
 pressed=a;msg=a==A_TWRP?MSG_TWRP:a==A_FASTBOOT?MSG_FASTBOOT:MSG_BOOTING;draw(now_ms());msleep(a==A_ANDROID?50:350);
 if(a==A_TWRP)do_reboot("boot-recovery");
 if(a==A_FASTBOOT)do_reboot("bootonce-bootloader");
 boot_android();}

static void run(void){
 int tp=-1;
 if(fb_open()<0){klog("pas d'affichage : Android direct",0);boot_android();}
 t0=tlast=now_ms();draw(t0);
 tp=tp_open(25,0);
 t0=tlast=now_ms();
 s64 tpscan=t0;
 const int RX=1024,RY=600;   /* tactile ~1024x600 ; dalle portrait : X inverse, ecran paysage yres x xres */
 struct ev e[64];s32 rx=0,ry=0;int contact=0,down=0,hit=-1;
 for(;;){
  s64 now=now_ms();
  if(tp<0&&now-tpscan>=250){tpscan=now;tp=tp_open(1,1);}
  if(!paused){int rem=AUTOBOOT_S*1000-(int)(now-t0);if(rem<=0)choose(A_ANDROID);
   int m=AUTOBOOT_S-(rem+999)/1000;if(m<0)m=0;msg=m;}
  else if(now-tlast>60000)choose(A_ANDROID);            /* oubli : Android au bout d'une minute */
  if(!paused||dirty){draw(now);dirty=0;}
  if(tp<0){msleep(40);continue;}
  struct{s32 fd;s16 ev,rev;}pf={tp,1/*POLLIN*/,0};sl ts[2]={0,40000000};
  if(sys6(SYS_ppoll,(sl)&pf,1,(sl)ts,0,0,0)<=0)continue;
  sl n=sys(SYS_read,tp,e,sizeof e,0);if(n<=0)continue;
  for(int i=0;i<(int)(n/sizeof(struct ev));i++){struct ev*p=&e[i];
   if(p->type==3&&(p->code==0x35||p->code==0)){rx=p->value;contact=1;continue;}
   if(p->type==3&&(p->code==0x36||p->code==1)){ry=p->value;contact=1;continue;}
   if(p->type==1&&p->code==0x14a/*BTN_TOUCH*/&&p->value==0){contact=0;continue;}
   if(!(p->type==0&&p->code==0))continue;           /* SYN_REPORT */
   tlast=now_ms();
   if(contact){int ly=(ry<0?0:ry>RY?RY:ry)*UI_H/RY;
    if(rot){int lx=(RX-(rx<0?0:rx>RX?RX:rx))*(int)yres/RX-(int)offx;ly=(ry<0?0:ry>RY?RY:ry)*(int)xres/RY-(int)offy;
     if(lx<0||lx>=UI_W)ly=-1;}
    int c=card_at(ly);
    if(!down){down=1;hit=c;paused=1;}
    pressed=(hit>=0&&c==hit)?hit:-1;}
   else{
    if(down&&pressed>=0)choose(pressed);
    down=0;hit=-1;pressed=-1;}
   if(paused)msg=MSG_PAUSED;
   dirty=1;contact=0;}}
}

void start_c(sl*sp){
 int argc=(int)sp[0];char**argv=(char**)(sp+1);char**envp=argv+argc+1;
 g_argv=argv;g_envp=envp;
 if(argc>=2&&streq(argv[1],"--test"))testmode=1;
 if(!testmode&&sys(SYS_getpid,0,0,0,0)!=1){
  /* pas PID 1 : appel par un lien (ueventd, watchdogd) avant le renommage -> le vrai init */
  sys(SYS_execve,"/init.stock",argv,envp,0);
  const char m[]="bootmenu: --test (TWRP) ou /init (PID 1)\n";sys(SYS_write,2,m,sizeof m-1,0);sys(SYS_exit,1,0,0,0);}
 if(!testmode){
  sys(SYS_mkdirat,AT_FDCWD,"/proc",0755,0);sys(SYS_mkdirat,AT_FDCWD,"/sys",0755,0);sys(SYS_mkdirat,AT_FDCWD,"/dev",0755,0);
  sys6(SYS_mount,(sl)"proc",(sl)"/proc",(sl)"proc",0,0,0);
  sys6(SYS_mount,(sl)"sysfs",(sl)"/sys",(sl)"sysfs",0,0,0);
  sys6(SYS_mount,(sl)"tmpfs",(sl)"/dev",(sl)"tmpfs",2/*NOSUID*/,(sl)"mode=0755",0);
  sys(SYS_mknodat,AT_FDCWD,"/dev/kmsg",0020000|0600,mkdev(1,11));
  sys(SYS_mkdirat,AT_FDCWD,"/dev/input",0755,0);
  kmsg=op("/dev/kmsg",O_WRONLY|O_CLOEXEC);}
 else kmsg=op("/dev/kmsg",O_WRONLY|O_CLOEXEC);
 klog("start",testmode?" (test)":0);
 run();}
__attribute__((naked)) void _start(void){asm volatile("mov r0, sp\n bl start_c\n mov r7,#1\n svc 0");}
