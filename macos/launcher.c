/* Starts PulseView or sigrok-cli from inside the app: says where the app's Python, decoders and FPGA design are,
 * fetches the board's firmware the first time, and then becomes the program.  The program is this one's name
 * with "-bin" after it. */
#include <limits.h>
#include <mach-o/dyld.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>
extern char **environ;

int main(int argc, char **argv)
{
	char raw[PATH_MAX], self[PATH_MAX], macos[PATH_MAX], res[PATH_MAX + 64], s[PATH_MAX + 128];
	uint32_t n = sizeof raw;
	(void)argc;
	if (_NSGetExecutablePath(raw, &n) || !realpath(raw, self)) return 127;
	strcpy(macos, self); *strrchr(macos, '/') = 0;
	snprintf(res, sizeof res, "%s/../Resources", macos);
	snprintf(s, sizeof s, "%s/python", res);   setenv("PYTHONHOME", s, 1);
	unsetenv("PYTHONPATH");
	setenv("PYTHONDONTWRITEBYTECODE", "1", 1);  /* a file written into the app would break its signature */
	snprintf(s, sizeof s, "%s/decoders", res); setenv("SIGROKDECODE_DIR", s, 0);
	snprintf(s, sizeof s, "%s/firmware", res); setenv("SIGROK_FIRMWARE_DIR", s, 0);
	snprintf(s, sizeof s, "%s/get-firmware.sh", res);
	char *a[] = {"/bin/sh", s, NULL}; pid_t pid;
	if (!posix_spawn(&pid, "/bin/sh", NULL, NULL, a, environ)) waitpid(pid, NULL, 0);
	snprintf(s, sizeof s, "%s-bin", self);
	argv[0] = s;
	execv(s, argv);
	perror(s);
	return 127;
}
