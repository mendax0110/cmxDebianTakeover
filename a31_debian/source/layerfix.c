/* 
 * NOTE AdrGos:
 *recovered original source for the A31 Allwinner framebuffer layer helper.
 * This binary needs to be in /system/bin/layerfix
 */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <linux/fb.h>

#define DISP_CMD_LAYER_SET_FB 0x44
#define DISP_CMD_LAYER_GET_FB 0x45
#define FBIOGET_LAYER_HDL_0 0x4700

int main(int argc, char **argv)
{
    int doset = argc > 1 && !strcmp(argv[1], "set");
    int fb = open("/dev/graphics/fb0", O_RDWR);
    int dp = open("/dev/disp", O_RDWR);

    if (fb < 0 || dp < 0)
    {
        perror("open");
        return 1;
    }

    unsigned long hdl = 0;
    printf("get hdl: %d hdl=%lu\n", ioctl(fb, FBIOGET_LAYER_HDL_0, &hdl), hdl);

    unsigned char buf[512];
    memset(buf, 0, sizeof buf);

    unsigned long a[4] = {0, hdl, (unsigned long)buf, 0};
    int r = ioctl(dp, DISP_CMD_LAYER_GET_FB, a);
    unsigned int *w = (unsigned int *)buf;

    printf("GET_FB: %d addr0=0x%x addr1=0x%x addr2=0x%x "
           "size=%ux%u fmt=%u\n",
           r, w[0], w[1], w[2], w[3], w[4], w[5]);

    if (!doset)
    {
		return 0;
	}

    struct fb_fix_screeninfo f;
    ioctl(fb, FBIOGET_FSCREENINFO, &f);

    unsigned char *p = mmap(0, f.smem_len, PROT_READ | PROT_WRITE, MAP_SHARED, fb, 0);
    if (p == MAP_FAILED)
    {
        perror("mmap");
        return 1;
    }

    memset(p, 0xff, f.smem_len);
    w[0] = f.smem_start;

    printf("SET_FB addr0=0x%x: %d\n", w[0], ioctl(dp, DISP_CMD_LAYER_SET_FB, a));

    memset(buf, 0, sizeof buf);
    r = ioctl(dp, DISP_CMD_LAYER_GET_FB, a);

    printf("re-GET_FB: %d addr0=0x%x\n", r, w[0]);
    sleep(8);
    return 0;
}
