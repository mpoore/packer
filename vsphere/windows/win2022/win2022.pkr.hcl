# ----------------------------------------------------------------------------
# Name:         win2022.pkr.hcl
# Description:  Build definition for Windows 2022
# Author:       Michael Poore (@mpoore)
# URL:          https://github.com/mpoore/packer
# ----------------------------------------------------------------------------

# -------------------------------------------------------------------------- #
#                           Packer Configuration                             #
# -------------------------------------------------------------------------- #
packer {
    required_version = ">= 1.16.3"
    required_plugins {
        vsphere = {
            version = ">= 2.5.1"
            source  = "github.com/vmware/vsphere"
        }
        salt = {
            version = ">= 0.7.0"
            source  = "github.com/mpoore/salt"
        }
    }
}

# -------------------------------------------------------------------------- #
#                              Local Variables                               #
# -------------------------------------------------------------------------- #
locals { 
    build_name_suffix           = var.build_branch == "main" ? "" : "-${ var.build_branch }"
    is_release_branch           = contains(["main", "dev"], var.build_branch)
    build_version               = formatdate("YY.MM-DD", timestamp())
    build_date                  = formatdate("YYYY-MM-DD hh:mm ZZZ", timestamp())
    core_autounattend           = {
                                    "Autounattend.xml" = templatefile("${abspath(path.root)}/cfg/Autounattend.pkrtpl.hcl", {
                                        admin_password              = var.admin_password
                                        build_username              = var.build_username
                                        build_password              = var.build_password
                                        build_guestos_language      = var.build_guestos_language
                                        build_guestos_systemlocale  = var.build_guestos_systemlocale
                                        build_guestos_keyboard      = var.build_guestos_keyboard
                                        build_guestos_timezone      = var.build_guestos_timezone
                                        build_windows_image         = "SERVERSTANDARDCORE"
                                        skip_windows_update         = var.skip_windows_update
                                    })
                                  }
    dexp_autounattend           = {
                                    "Autounattend.xml" = templatefile("${abspath(path.root)}/cfg/Autounattend.pkrtpl.hcl", {
                                        admin_password              = var.admin_password
                                        build_username              = var.build_username
                                        build_password              = var.build_password
                                        build_guestos_language      = var.build_guestos_language
                                        build_guestos_systemlocale  = var.build_guestos_systemlocale
                                        build_guestos_keyboard      = var.build_guestos_keyboard
                                        build_guestos_timezone      = var.build_guestos_timezone
                                        build_windows_image         = "SERVERSTANDARD"
                                        skip_windows_update         = var.skip_windows_update
                                    })
                                  }
    vm_description              = "OS: ${ var.meta_os_vendor } ${ var.meta_os_family } ${ var.meta_os_version } (${ var.meta_os_subversion })\nVER: ${ local.build_version } (${ var.build_branch })\nDATE: ${ local.build_date }\nISO: ${ var.os_iso_file }"
}

# -------------------------------------------------------------------------- #
#                       Template Source Definitions                          #
# -------------------------------------------------------------------------- #
source "vsphere-iso" "win2022stddexp" {
    # vCenter
    vcenter_server              = var.vcenter_server
    username                    = var.vcenter_username
    password                    = var.vcenter_password
    insecure_connection         = var.vcenter_insecure
    datacenter                  = var.vcenter_datacenter
    cluster                     = var.vcenter_cluster
    folder                      = var.vcenter_folder
    datastore                   = var.vcenter_datastore

    # Content Library and Template Settings
    convert_to_template         = var.vcenter_convert_template && local.is_release_branch
    create_snapshot             = var.vcenter_snapshot
    snapshot_name               = var.vcenter_snapshot_name
    dynamic "content_library_destination" {
        for_each = (var.vcenter_content_library != null && local.is_release_branch) ? [1] : []
            content {
                library         = var.vcenter_content_library
                name            = "${ source.name }${ local.build_name_suffix }"
                description     = local.vm_description
                ovf             = var.vcenter_content_library_ovf
                destroy         = var.vcenter_content_library_destroy
                skip_import     = var.vcenter_content_library_skip
            }
    }

    # Virtual Machine
    guest_os_type               = var.build_guestos_type
    vm_name                     = "${ source.name }${ local.build_name_suffix }"
    notes                       = local.vm_description
    firmware                    = var.vm_firmware
    CPUs                        = var.vm_cpu_sockets
    cpu_cores                   = var.vm_cpu_cores
    CPU_hot_plug                = var.vm_cpu_hotadd
    RAM                         = var.vm_mem_size
    RAM_hot_plug                = var.vm_mem_hotadd
    cdrom_type                  = var.vm_cdrom_type
    remove_cdrom                = var.vm_cdrom_remove
    disk_controller_type        = var.vm_disk_controller
    storage {
        disk_size               = var.vm_disk_size
        disk_thin_provisioned   = var.vm_disk_thin
    }
    network_adapters {
        network                 = var.vcenter_network
        network_card            = var.vm_nic_type
    }

    # Removeable Media
    iso_paths                   = [ "[${ var.vcenter_iso_datastore }] ${ var.os_iso_path }/${ var.os_iso_file }", "[] /vmimages/tools-isoimages/windows.iso" ]
    cd_files                    = [ "scripts/windows/" ]
    cd_content                  = local.dexp_autounattend

    # Boot and Provisioner
    boot_order                  = var.vm_boot_order
    boot_wait                   = var.vm_boot_wait
    boot_command                = [ "<spacebar>" ]
    ip_wait_timeout             = var.build_ip_timeout
    communicator                = "winrm"
    winrm_username              = var.admin_username
    winrm_password              = var.admin_password
    winrm_timeout               = var.build_winrm_timeout
    shutdown_command            = "shutdown /s /t 10 /f /d p:4:1 /c \"Packer Complete\""
    shutdown_timeout            = var.build_shutdown_timeout
}

source "vsphere-iso" "win2022stdcore" {
    # vCenter
    vcenter_server              = var.vcenter_server
    username                    = var.vcenter_username
    password                    = var.vcenter_password
    insecure_connection         = var.vcenter_insecure
    datacenter                  = var.vcenter_datacenter
    cluster                     = var.vcenter_cluster
    folder                      = var.vcenter_folder
    datastore                   = var.vcenter_datastore

    # Content Library and Template Settings
    convert_to_template         = var.vcenter_convert_template && local.is_release_branch
    create_snapshot             = var.vcenter_snapshot
    snapshot_name               = var.vcenter_snapshot_name
    dynamic "content_library_destination" {
        for_each = (var.vcenter_content_library != null && local.is_release_branch) ? [1] : []
            content {
                library         = var.vcenter_content_library
                name            = "${ source.name }${ local.build_name_suffix }"
                description     = local.vm_description
                ovf             = var.vcenter_content_library_ovf
                destroy         = var.vcenter_content_library_destroy
                skip_import     = var.vcenter_content_library_skip
            }
    }

    # Virtual Machine
    guest_os_type               = var.build_guestos_type
    vm_name                     = "${ source.name }${ local.build_name_suffix }"
    notes                       = local.vm_description
    firmware                    = var.vm_firmware
    CPUs                        = var.vm_cpu_sockets
    cpu_cores                   = var.vm_cpu_cores
    CPU_hot_plug                = var.vm_cpu_hotadd
    RAM                         = var.vm_mem_size
    RAM_hot_plug                = var.vm_mem_hotadd
    cdrom_type                  = var.vm_cdrom_type
    remove_cdrom                = var.vm_cdrom_remove
    disk_controller_type        = var.vm_disk_controller
    storage {
        disk_size               = var.vm_disk_size
        disk_thin_provisioned   = var.vm_disk_thin
    }
    network_adapters {
        network                 = var.vcenter_network
        network_card            = var.vm_nic_type
    }

    # Removeable Media
    iso_paths                   = [ "[${ var.vcenter_iso_datastore }] ${ var.os_iso_path }/${ var.os_iso_file }", "[] /vmimages/tools-isoimages/windows.iso" ]
    cd_files                    = [ "scripts/windows/" ]
    cd_content                  = local.core_autounattend

    # Boot and Provisioner
    boot_order                  = var.vm_boot_order
    boot_wait                   = var.vm_boot_wait
    boot_command                = [ "<spacebar>" ]
    ip_wait_timeout             = var.build_ip_timeout
    communicator                = "winrm"
    winrm_username              = var.admin_username
    winrm_password              = var.admin_password
    winrm_timeout               = var.build_winrm_timeout
    shutdown_command            = "shutdown /s /t 10 /f /d p:4:1 /c \"Packer Complete\""
    shutdown_timeout            = var.build_shutdown_timeout
}

# -------------------------------------------------------------------------- #
#                             Build Management                               #
# -------------------------------------------------------------------------- #
build {
    # Build sources
    sources                 = [ "source.vsphere-iso.win2022stddexp",
                                "source.vsphere-iso.win2022stdcore" ]
    
    # Restart so updates installed by windows-setup.ps1 complete
    provisioner "windows-restart" {
        restart_timeout     = "30m"
    }

    # Second Windows Update pass, for anything that only became applicable
    # once the first pass completed. Kept out of the Salt run because
    # installing updates can drop the WinRM connection: the update task keeps
    # running in the guest, and a retry waits for it to finish.
    provisioner "powershell" {
        pause_before        = "5m"
        script              = "scripts/windows/windows-update.ps1"
        environment_vars    = [ "SKIPWINDOWSUPDATE=${ var.skip_windows_update }" ]
        max_retries         = 5
    }

    # Restart so those updates complete before Salt runs
    provisioner "windows-restart" {
        restart_timeout     = "30m"
    }

    # Salt State provisioning
    provisioner "salt" {
        pause_before        = "5m"
        state_tree          = var.state_tree
        pillar_tree         = var.pillar_tree
        environment_vars    = [ "BUILDVERSION=${ local.build_version }", "BUILDDATE=${ local.build_date }", "BUILDBRANCH=${ var.build_branch }", "SALT_MASTER=${ var.salt_master }", "ROOTPEMFILES=${ var.root_pem_files }", "ISSUINGPEMFILES=${ var.issuing_pem_files }" ]
    }      
    
    post-processor "manifest" {
        output              = "manifests/vsphere-${source.name}.txt"
        strip_path          = true
        custom_data         = {
            vcenter_fqdn    = var.vcenter_server
            vcenter_folder  = var.vcenter_folder
            iso_file        = var.os_iso_file
            build_branch    = var.build_branch
            build_repo      = var.build_repo
            build_version   = local.build_version
            build_date      = local.build_date
        }
    }
}