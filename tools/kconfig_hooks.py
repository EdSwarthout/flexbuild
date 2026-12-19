import kconfiglib
import os
import sys
import multiprocessing

def check_and_fix_config():
    # Use current directory as project root
    project_root = os.getcwd()
    config_file = ".config"
    
    if not os.path.exists(config_file):
        print(f"Error: {config_file} not found. Please run menuconfig first.")
        sys.exit(1)

    # Load Kconfig model and the current .config
    kconf = kconfiglib.Kconfig("Kconfig")
    kconf.load_config(config_file)

    needs_rewrite = False

    # Logic 1: Handle JOBS (If 0, set to CPU core count)
    jobs_sym = kconf.syms.get("JOBS")
    if jobs_sym:
        try:
            val = int(jobs_sym.str_value)
            if val == 0:
                cpu_count = multiprocessing.cpu_count()
                # Clamp to the Kconfig range: kconfiglib ignores (and keeps
                # 0, i.e. make -j0 -> serial build) an out-of-range value.
                for low, high, cond in jobs_sym.ranges:
                    if kconfiglib.expr_value(cond):
                        cpu_count = max(int(low.str_value), min(cpu_count, int(high.str_value)))
                        break
                print(f"[*] JOBS is 0, auto-setting to CPU cores: {cpu_count}")
                jobs_sym.set_value(str(cpu_count))
                needs_rewrite = True
        except ValueError:
            print("Warning: JOBS is not a valid integer, skipping auto-set.")

    # Logic 2: Check each LINUX_EXTRA_CONFIG file before continuing
    linux_sym = kconf.syms.get("LINUX_EXTRA_CONFIG")
    if linux_sym and linux_sym.str_value.strip():
        paths = [
            os.path.join(project_root, "configs", "linux", name)
            for name in linux_sym.str_value.split()
        ]
        missing = [path for path in paths if not os.path.isfile(path)]
        if missing:
            for path in missing:
                print(f"[!] File not found: {path}", file=sys.stderr)
            sys.exit(1)
        for path in paths:
            print(f"[*] Linux extra config verified: {path}")

    # Logic 3: Check CUSTOM_SDK_CONFIG file existence
    # If file is missing, clear the value
    sdk_sym = kconf.syms.get("CUSTOM_SDK_CONFIG")
    if sdk_sym and sdk_sym.str_value.strip():
        file_name = sdk_sym.str_value.strip()
        path = os.path.join(project_root, "configs", file_name)
        if not os.path.exists(path):
            print(f"[!] File not found: {path}. Clearing CUSTOM_SDK_CONFIG.")
            sdk_sym.set_value("")
            needs_rewrite = True
        else:
            print(f"[*] SDK config verified: {path}")

    # Sync memory values back to .config if any changes were made
    if needs_rewrite:
        # write_config will update the .config file with the new values
        kconf.write_config(config_file)
        print("[*] .config has been updated and synchronized.")

if __name__ == "__main__":
    check_and_fix_config()

