/* ==============================================================================
 * AuralisOS Graphical System Installer: auralis-installer
 * Framework: C11, GTK4, musl libc
 * Desktop Integration: Liquid Glass Frosted UI with Dual-Kawase Blur
 * Modes:
 *   1. "Install Next to Windows" (Zero-Repartitioning Loopback Dual-Boot)
 *   2. "Native Drive Install" (Entire Disk)
 * ============================================================================== */

#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <gtk/gtk.h>
#include <glib.h>

typedef struct {
    GtkWidget *window;
    GtkWidget *stack;
    
    /* Page 1: Welcome */
    GtkWidget *radio_loopback;
    GtkWidget *radio_native;
    
    /* Page 2: Target Selection */
    GtkWidget *combo_targets;
    GtkWidget *entry_user;
    GtkWidget *entry_pass;
    GtkWidget *entry_pass_confirm;
    GtkWidget *entry_host;
    GtkWidget *lbl_target_info;
    
    /* Page 3: Progress */
    GtkWidget *progress_bar;
    GtkWidget *lbl_status;
    GtkWidget *spinner;
    
    /* Page 4: Complete */
    GtkWidget *lbl_complete;
    
    /* State */
    char selected_mode[32];
    char selected_target[128];
    GPid backend_pid;
    GIOChannel *io_channel;

    gboolean backend_exited;
    gboolean backend_output_closed;
    gboolean backend_exit_ok;
    gboolean backend_success;
    char backend_error[512];
} InstallerApp;

static InstallerApp app_data;

/* Probe whole disks for native installs and NTFS partitions for loopback. */
static void populate_targets(InstallerApp *app) {
    gtk_combo_box_text_remove_all(GTK_COMBO_BOX_TEXT(app->combo_targets));

    gboolean loopback = (strcmp(app->selected_mode, "loopback") == 0);
    FILE *fp = popen("lsblk -b -P -p -n -o NAME,TYPE,SIZE 2>/dev/null", "r");

    if (!fp) {
        gtk_combo_box_text_append(
            GTK_COMBO_BOX_TEXT(app->combo_targets),
            "none", "Unable to enumerate storage devices");
        return;
    }

    char line[512];
    int count = 0;

    while (fgets(line, sizeof(line), fp)) {
        char device[256] = "";
        char type[32] = "";
        unsigned long long bytes = 0;

        if (sscanf(line,
                   "NAME=\"%255[^\"]\" TYPE=\"%31[^\"]\" SIZE=\"%llu\"",
                   device, type, &bytes) != 3)
            continue;

        if (strncmp(device, "/dev/", 5) != 0 ||
            strspn(device,
                   "/dev/abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-")
                != strlen(device))
            continue;

        const char *base = strrchr(device, '/');
        base = base ? base + 1 : device;

        if (g_str_has_prefix(base, "zram") ||
            g_str_has_prefix(base, "loop") ||
            g_str_has_prefix(base, "ram"))
            continue;

        if (loopback) {
            if (strcmp(type, "part") != 0)
                continue;

            char cmd[512];
            char fstype[64] = "";

            snprintf(cmd, sizeof(cmd),
                     "blkid -s TYPE -o value -- '%s' 2>/dev/null",
                     device);

            FILE *fs_fp = popen(cmd, "r");
            if (!fs_fp)
                continue;

            if (fgets(fstype, sizeof(fstype), fs_fp))
                fstype[strcspn(fstype, "\r\n")] = '\0';

            pclose(fs_fp);

            if (g_ascii_strcasecmp(fstype, "ntfs") != 0 &&
                g_ascii_strcasecmp(fstype, "ntfs3") != 0)
                continue;
        } else {
            if (strcmp(type, "disk") != 0)
                continue;
        }

        char desc[512];
        double gb = (double)bytes / (1024.0 * 1024.0 * 1024.0);

        if (loopback) {
            snprintf(desc, sizeof(desc),
                     "Windows NTFS partition %s (%.1f GB)",
                     device, gb);
        } else {
            snprintf(desc, sizeof(desc),
                     "Disk %s (%.1f GB) — entire disk will be erased",
                     device, gb);
        }

        gtk_combo_box_text_append(
            GTK_COMBO_BOX_TEXT(app->combo_targets), device, desc);
        count++;
    }

    pclose(fp);

    if (count > 0) {
        gtk_combo_box_set_active(GTK_COMBO_BOX(app->combo_targets), 0);
    } else {
        gtk_combo_box_text_append(
            GTK_COMBO_BOX_TEXT(app->combo_targets),
            "none",
            loopback ? "No NTFS Windows partitions detected"
                     : "No whole disks detected");
    }
}

/* Backend output and process monitoring */

static void process_backend_line(InstallerApp *app, const gchar *line) {
    if (g_str_has_prefix(line, "PROGRESS: ")) {
        int pct = CLAMP(atoi(line + 10), 0, 100);
        gtk_progress_bar_set_fraction(
            GTK_PROGRESS_BAR(app->progress_bar), (double)pct / 100.0);

    } else if (g_str_has_prefix(line, "STATUS: ")) {
        gtk_label_set_text(GTK_LABEL(app->lbl_status), line + 8);

    } else if (g_str_has_prefix(line, "ERROR:")) {
        const gchar *detail = line + 6;
        while (*detail == ' ') detail++;

        g_snprintf(app->backend_error, sizeof(app->backend_error),
                   "%s", detail);

        gtk_spinner_stop(GTK_SPINNER(app->spinner));
        gtk_label_set_text(GTK_LABEL(app->lbl_status),
                           app->backend_error);

    } else if (g_strcmp0(line, "SUCCESS") == 0) {
        app->backend_success = TRUE;
    }
}

static void maybe_finish_backend(InstallerApp *app) {
    if (!app->backend_exited || !app->backend_output_closed)
        return;

    gtk_spinner_stop(GTK_SPINNER(app->spinner));

    if (app->backend_exit_ok &&
        app->backend_success &&
        app->backend_error[0] == '\0') {

        gtk_progress_bar_set_fraction(
            GTK_PROGRESS_BAR(app->progress_bar), 1.0);
        gtk_stack_set_visible_child_name(
            GTK_STACK(app->stack), "complete");

    } else if (app->backend_error[0] != '\0') {
        gchar *message = g_strdup_printf(
            "Installation failed: %s", app->backend_error);
        gtk_label_set_text(GTK_LABEL(app->lbl_status), message);
        g_free(message);

    } else if (!app->backend_exit_ok) {
        gtk_label_set_text(GTK_LABEL(app->lbl_status),
                           "Installer backend exited unsuccessfully.");

    } else {
        gtk_label_set_text(GTK_LABEL(app->lbl_status),
                           "Installer exited without reporting SUCCESS.");
    }
}

static gboolean on_backend_output(GIOChannel *source,
                                  GIOCondition condition,
                                  gpointer data) {
    (void)condition;

    InstallerApp *app = (InstallerApp *)data;
    gchar *line = NULL;
    gsize length = 0;
    GError *error = NULL;

    GIOStatus status = g_io_channel_read_line(
        source, &line, &length, NULL, &error);

    if (status == G_IO_STATUS_NORMAL ||
        status == G_IO_STATUS_EOF) {

        if (line != NULL) {
            line[strcspn(line, "\r\n")] = '\0';
            process_backend_line(app, line);
            g_free(line);
        }

        if (status == G_IO_STATUS_NORMAL) {
            if (error) g_error_free(error);
            return TRUE;
        }
    }

    if (status == G_IO_STATUS_AGAIN) {
        if (error) g_error_free(error);
        return TRUE;
    }

    if (error != NULL) {
        if (app->backend_error[0] == '\0') {
            g_snprintf(app->backend_error,
                       sizeof(app->backend_error),
                       "Could not read installer output: %s",
                       error->message);
        }
        g_error_free(error);
    }

    if (app->io_channel == source) {
        GIOChannel *channel = app->io_channel;
        app->io_channel = NULL;
        g_io_channel_unref(channel);
    }

    app->backend_output_closed = TRUE;
    maybe_finish_backend(app);
    return FALSE;
}

static void on_backend_exit(GPid pid, gint wait_status, gpointer data) {
    InstallerApp *app = (InstallerApp *)data;
    GError *error = NULL;

    app->backend_exited = TRUE;
    app->backend_exit_ok =
        g_spawn_check_wait_status(wait_status, &error);

    app->backend_pid = 0;
    g_spawn_close_pid(pid);

    if (!app->backend_exit_ok && app->backend_error[0] == '\0') {
        g_snprintf(app->backend_error,
                   sizeof(app->backend_error),
                   "Backend process failed: %s",
                   error ? error->message : "unknown exit status");
    }

    if (error) g_error_free(error);

    maybe_finish_backend(app);
}

static void do_start_installation(InstallerApp *app) {
    const char *user = gtk_editable_get_text(
        GTK_EDITABLE(app->entry_user));
    const char *pass = gtk_editable_get_text(
        GTK_EDITABLE(app->entry_pass));
    const char *host = gtk_editable_get_text(
        GTK_EDITABLE(app->entry_host));

    if (!user || strlen(user) == 0) user = "auralis";
    if (!host || strlen(host) == 0) host = "auralis";

    app->backend_exited = FALSE;
    app->backend_output_closed = FALSE;
    app->backend_exit_ok = FALSE;
    app->backend_success = FALSE;
    app->backend_error[0] = '\0';

    gtk_stack_set_visible_child_name(GTK_STACK(app->stack), "progress");
    gtk_spinner_start(GTK_SPINNER(app->spinner));
    gtk_progress_bar_set_fraction(
        GTK_PROGRESS_BAR(app->progress_bar), 0.05);
    gtk_label_set_text(GTK_LABEL(app->lbl_status),
                       "Starting installation process...");

    char *argv[] = {
        "/bin/sh",
        "/usr/local/bin/auralis-installer-backend",
        app->selected_mode,
        app->selected_target,
        (char *)host,
        (char *)user,
        NULL
    };

    gint in_fd = -1;
    gint out_fd = -1;
    GError *err = NULL;

    if (g_spawn_async_with_pipes(
            NULL, argv, NULL, G_SPAWN_DO_NOT_REAP_CHILD,
            NULL, NULL, &app->backend_pid,
            &in_fd, &out_fd, NULL, &err)) {

        app->io_channel = g_io_channel_unix_new(out_fd);
        g_io_channel_set_encoding(app->io_channel, NULL, NULL);
        g_io_channel_set_close_on_unref(app->io_channel, TRUE);

        g_io_add_watch(
            app->io_channel,
            G_IO_IN | G_IO_HUP | G_IO_ERR | G_IO_NVAL,
            on_backend_output, app);

        g_child_watch_add(
            app->backend_pid, on_backend_exit, app);

        /* Send the password through stdin, never through process arguments. */
        GIOChannel *input_channel = g_io_channel_unix_new(in_fd);
        g_io_channel_set_encoding(input_channel, NULL, NULL);
        g_io_channel_set_close_on_unref(input_channel, TRUE);

        GError *write_error = NULL;
        GIOStatus write_status = g_io_channel_write_chars(
            input_channel, pass, -1, NULL, &write_error);

        if (write_status == G_IO_STATUS_NORMAL) {
            write_status = g_io_channel_write_chars(
                input_channel, "\n", 1, NULL, &write_error);
        }

        if (write_status == G_IO_STATUS_NORMAL) {
            write_status = g_io_channel_flush(
                input_channel, &write_error);
        }

        g_io_channel_unref(input_channel);

        if (write_status != G_IO_STATUS_NORMAL) {
            g_snprintf(app->backend_error,
                       sizeof(app->backend_error),
                       "Could not securely send password.");

            gtk_spinner_stop(GTK_SPINNER(app->spinner));
            gtk_label_set_text(GTK_LABEL(app->lbl_status),
                               app->backend_error);

            if (write_error) g_error_free(write_error);
        }

    } else {
        gtk_spinner_stop(GTK_SPINNER(app->spinner));

        if (err) {
            gtk_label_set_text(
                GTK_LABEL(app->lbl_status), err->message);
            g_error_free(err);
        } else {
            gtk_label_set_text(
                GTK_LABEL(app->lbl_status),
                "Error: Failed to launch installer backend.");
        }
    }
}

static void on_confirm_dialog_response(GtkDialog *dialog, int response_id, gpointer user_data) {
    InstallerApp *app = (InstallerApp *)user_data;
    gtk_window_destroy(GTK_WINDOW(dialog));
    if (response_id == GTK_RESPONSE_ACCEPT) {
        do_start_installation(app);
    }
}

static void on_error_dialog_response(GtkDialog *dialog, int response_id,
                                     gpointer user_data) {
    (void)response_id;
    (void)user_data;
    gtk_window_destroy(GTK_WINDOW(dialog));
}

static void on_install_now_clicked(GtkWidget *btn, gpointer data) {
    (void)btn;
    InstallerApp *app = (InstallerApp *)data;

    const char *password = gtk_editable_get_text(
        GTK_EDITABLE(app->entry_pass));
    const char *confirm = gtk_editable_get_text(
        GTK_EDITABLE(app->entry_pass_confirm));

    if (!password || strlen(password) == 0) {
        GtkWidget *dialog = gtk_message_dialog_new(
            GTK_WINDOW(app->window), GTK_DIALOG_MODAL,
            GTK_MESSAGE_ERROR, GTK_BUTTONS_OK,
            "Password cannot be empty.");
        g_signal_connect(dialog, "response",
                         G_CALLBACK(on_error_dialog_response), NULL);
        gtk_widget_set_visible(dialog, TRUE);
        return;
    }

    if (g_strcmp0(password, confirm) != 0) {
        GtkWidget *dialog = gtk_message_dialog_new(
            GTK_WINDOW(app->window), GTK_DIALOG_MODAL,
            GTK_MESSAGE_ERROR, GTK_BUTTONS_OK,
            "Passwords do not match.");
        g_signal_connect(dialog, "response",
                         G_CALLBACK(on_error_dialog_response), NULL);
        gtk_widget_set_visible(dialog, TRUE);
        return;
    }

    const char *target =
        gtk_combo_box_get_active_id(GTK_COMBO_BOX(app->combo_targets));

    if (!target || strlen(target) == 0 || strcmp(target, "none") == 0) {
        GtkWidget *dialog = gtk_message_dialog_new(
            GTK_WINDOW(app->window), GTK_DIALOG_MODAL,
            GTK_MESSAGE_ERROR, GTK_BUTTONS_OK,
            "No suitable installation target is available.");
        g_signal_connect(dialog, "response",
                         G_CALLBACK(on_error_dialog_response), NULL);
        gtk_widget_set_visible(dialog, TRUE);
        return;
    }

    snprintf(app->selected_target, sizeof(app->selected_target),
             "%s", target);

    if (strcmp(app->selected_mode, "native") == 0) {
        /* Ask for confirmation before wiping disk in native mode */
        GtkWidget *dialog = gtk_dialog_new_with_buttons(
            "Confirm Disk Installation",
            GTK_WINDOW(app->window),
            GTK_DIALOG_MODAL | GTK_DIALOG_DESTROY_WITH_PARENT,
            "Cancel", GTK_RESPONSE_CANCEL,
            "Wipe & Install", GTK_RESPONSE_ACCEPT,
            NULL);

        GtkWidget *content_area = gtk_dialog_get_content_area(GTK_DIALOG(dialog));
        GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 12);
        gtk_widget_set_margin_start(box, 20);
        gtk_widget_set_margin_end(box, 20);
        gtk_widget_set_margin_top(box, 20);
        gtk_widget_set_margin_bottom(box, 20);

        char warn_msg[512];
        snprintf(warn_msg, sizeof(warn_msg),
                 "⚠️ WARNING: You are about to install AuralisOS natively onto:\n\n    %s\n\nAll existing partitions and data on this drive may be PERMANENTLY ERASED.\nAre you sure you want to proceed?",
                 app->selected_target);

        GtkWidget *lbl_warn = gtk_label_new(warn_msg);
        gtk_label_set_wrap(GTK_LABEL(lbl_warn), TRUE);
        gtk_box_append(GTK_BOX(box), lbl_warn);
        gtk_box_append(GTK_BOX(content_area), box);

        g_signal_connect(dialog, "response", G_CALLBACK(on_confirm_dialog_response), app);
        gtk_widget_set_visible(dialog, TRUE);
    } else {
        do_start_installation(app);
    }
}

static void on_show_password_toggled(GtkCheckButton *btn, gpointer user_data) {
    InstallerApp *app = (InstallerApp *)user_data;
    gboolean active = gtk_check_button_get_active(btn);
    gtk_entry_set_visibility(GTK_ENTRY(app->entry_pass), active);
    gtk_entry_set_visibility(GTK_ENTRY(app->entry_pass_confirm), active);
}

static void on_continue_clicked(GtkWidget *btn, gpointer data) {
    (void)btn;
    InstallerApp *app = (InstallerApp *)data;

    if (gtk_check_button_get_active(GTK_CHECK_BUTTON(app->radio_loopback))) {
        strcpy(app->selected_mode, "loopback");
        gtk_label_set_text(GTK_LABEL(app->lbl_target_info),
            "Mode: Install Next to Windows (Loopback)\n"
            "Creates \\AuralisOS\\rootfs.img (24 GB) on your selected Windows C: NTFS partition.\n"
            "Zero disk repartitioning required. 100% reversible.");
    } else {
        strcpy(app->selected_mode, "native");
        gtk_label_set_text(GTK_LABEL(app->lbl_target_info),
            "Mode: Native Drive Install (Entire Disk)\n"
            "Erases the entire selected disk and creates GPT, EFI, and ext4 partitions.\n"
            "WARNING: All data on the selected disk will be permanently erased.");
    }

    populate_targets(app);
    gtk_stack_set_visible_child_name(GTK_STACK(app->stack), "target");
}

static void on_back_clicked(GtkWidget *btn, gpointer data) {
    (void)btn;
    InstallerApp *app = (InstallerApp *)data;
    gtk_stack_set_visible_child_name(GTK_STACK(app->stack), "welcome");
}

static void on_try_live_clicked(GtkWidget *btn, gpointer data) {
    (void)btn;
    InstallerApp *app = (InstallerApp *)data;
    gtk_window_close(GTK_WINDOW(app->window));
}

static void on_reboot_clicked(GtkWidget *btn, gpointer data) {
    (void)btn;
    (void)data;
    if (fork() == 0) {
        execl("/sbin/reboot", "reboot", NULL);
        exit(0);
    }
}

/* UI Construction */
static void activate(GtkApplication *gtk_app, gpointer user_data) {
    (void)user_data;
    InstallerApp *app = &app_data;

    app->window = gtk_application_window_new(gtk_app);
    gtk_window_set_title(GTK_WINDOW(app->window), "AuralisOS System Installer");
    gtk_window_set_default_size(GTK_WINDOW(app->window), 720, 520);
    gtk_window_set_resizable(GTK_WINDOW(app->window), FALSE);
    gtk_window_set_icon_name(GTK_WINDOW(app->window), "auralis-installer");

    /* Apply CSS Styling */
    GtkCssProvider *css = gtk_css_provider_new();
    const char *style_path = "/usr/share/auralis-installer/style.css";
    if (access(style_path, R_OK) == 0) {
        gtk_css_provider_load_from_path(css, style_path);
    } else if (access("style.css", R_OK) == 0) {
        gtk_css_provider_load_from_path(css, "style.css");
    }
    gtk_style_context_add_provider_for_display(
        gdk_display_get_default(),
        GTK_STYLE_PROVIDER(css),
        GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);

    app->stack = gtk_stack_new();
    gtk_stack_set_transition_type(GTK_STACK(app->stack), GTK_STACK_TRANSITION_TYPE_SLIDE_LEFT_RIGHT);
    gtk_window_set_child(GTK_WINDOW(app->window), app->stack);

    /* --------------------------------------------------------------------------
     * Page 1: Welcome & Mode Selection
     * -------------------------------------------------------------------------- */
    GtkWidget *box_welcome = gtk_box_new(GTK_ORIENTATION_VERTICAL, 16);
    gtk_widget_set_margin_start(box_welcome, 36);
    gtk_widget_set_margin_end(box_welcome, 36);
    gtk_widget_set_margin_top(box_welcome, 32);
    gtk_widget_set_margin_bottom(box_welcome, 32);

    GtkWidget *lbl_title = gtk_label_new("Welcome to AuralisOS");
    gtk_widget_add_css_class(lbl_title, "installer-title");
    gtk_box_append(GTK_BOX(box_welcome), lbl_title);

    GtkWidget *lbl_subtitle = gtk_label_new("Ultra-Low-Memory Linux (<95 MB Idle RAM) with Liquid Glass Wayland Desktop");
    gtk_widget_add_css_class(lbl_subtitle, "installer-subtitle");
    gtk_box_append(GTK_BOX(box_welcome), lbl_subtitle);

    /* Card 1: Loopback Dual-Boot */
    GtkWidget *card_loop = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6);
    gtk_widget_add_css_class(card_loop, "mode-card");
    app->radio_loopback = gtk_check_button_new_with_label("Install Next to Windows (Safe Co-Existence Dual-Boot)");
    gtk_widget_add_css_class(app->radio_loopback, "mode-radio");
    gtk_check_button_set_active(GTK_CHECK_BUTTON(app->radio_loopback), TRUE);
    GtkWidget *lbl_loop_desc = gtk_label_new("Installs inside a 24 GB sparse file (C:\\AuralisOS\\rootfs.img) on your existing Windows NTFS drive.\nZero disk repartitioning. Completely safe and reversible with 1-click.");
    gtk_label_set_wrap(GTK_LABEL(lbl_loop_desc), TRUE);
    gtk_widget_add_css_class(lbl_loop_desc, "mode-desc");
    gtk_box_append(GTK_BOX(card_loop), app->radio_loopback);
    gtk_box_append(GTK_BOX(card_loop), lbl_loop_desc);
    gtk_box_append(GTK_BOX(box_welcome), card_loop);

    /* Card 2: Native Drive Install */
    GtkWidget *card_native = gtk_box_new(GTK_ORIENTATION_VERTICAL, 6);
    gtk_widget_add_css_class(card_native, "mode-card");
    app->radio_native = gtk_check_button_new_with_label("Native Disk Installation (Entire Drive)");
    gtk_widget_add_css_class(app->radio_native, "mode-radio");
    gtk_check_button_set_group(GTK_CHECK_BUTTON(app->radio_native), GTK_CHECK_BUTTON(app->radio_loopback));
    GtkWidget *lbl_native_desc = gtk_label_new("Installs to an entire hard drive or SSD. Erases the disk and creates EFI and ext4 partitions.");
    gtk_label_set_wrap(GTK_LABEL(lbl_native_desc), TRUE);
    gtk_widget_add_css_class(lbl_native_desc, "mode-desc");
    gtk_box_append(GTK_BOX(card_native), app->radio_native);
    gtk_box_append(GTK_BOX(card_native), lbl_native_desc);
    gtk_box_append(GTK_BOX(box_welcome), card_native);

    /* Buttons */
    GtkWidget *btn_box_1 = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
    gtk_widget_set_halign(btn_box_1, GTK_ALIGN_END);
    gtk_widget_set_margin_top(btn_box_1, 16);

    GtkWidget *btn_try_live = gtk_button_new_with_label("Try Live Desktop First");
    gtk_widget_add_css_class(btn_try_live, "btn-secondary");
    g_signal_connect(btn_try_live, "clicked", G_CALLBACK(on_try_live_clicked), app);

    GtkWidget *btn_continue = gtk_button_new_with_label("Continue to Install →");
    gtk_widget_add_css_class(btn_continue, "btn-primary");
    g_signal_connect(btn_continue, "clicked", G_CALLBACK(on_continue_clicked), app);

    gtk_box_append(GTK_BOX(btn_box_1), btn_try_live);
    gtk_box_append(GTK_BOX(btn_box_1), btn_continue);
    gtk_box_append(GTK_BOX(box_welcome), btn_box_1);

    gtk_stack_add_named(GTK_STACK(app->stack), box_welcome, "welcome");

    /* --------------------------------------------------------------------------
     * Page 2: Target Selection & Credentials
     * -------------------------------------------------------------------------- */
    GtkWidget *box_target = gtk_box_new(GTK_ORIENTATION_VERTICAL, 14);
    gtk_widget_set_margin_start(box_target, 36);
    gtk_widget_set_margin_end(box_target, 36);
    gtk_widget_set_margin_top(box_target, 28);
    gtk_widget_set_margin_bottom(box_target, 28);

    GtkWidget *lbl_target_hdr = gtk_label_new("Target Configuration");
    gtk_widget_add_css_class(lbl_target_hdr, "installer-title");
    gtk_box_append(GTK_BOX(box_target), lbl_target_hdr);

    app->lbl_target_info = gtk_label_new("");
    gtk_widget_add_css_class(app->lbl_target_info, "info-banner");
    gtk_box_append(GTK_BOX(box_target), app->lbl_target_info);

    /* Target Drive Selector */
    GtkWidget *lbl_drive = gtk_label_new("Select Target Partition or Drive:");
    gtk_widget_set_halign(lbl_drive, GTK_ALIGN_START);
    gtk_box_append(GTK_BOX(box_target), lbl_drive);

    app->combo_targets = gtk_combo_box_text_new();
    gtk_widget_add_css_class(app->combo_targets, "target-dropdown");
    gtk_box_append(GTK_BOX(box_target), app->combo_targets);

    /* User details grid */
    GtkWidget *grid = gtk_grid_new();
    gtk_grid_set_column_spacing(GTK_GRID(grid), 12);
    gtk_grid_set_row_spacing(GTK_GRID(grid), 10);
    gtk_widget_set_margin_top(grid, 8);

    GtkWidget *lbl_u = gtk_label_new("Username:");
    gtk_widget_set_halign(lbl_u, GTK_ALIGN_END);
    app->entry_user = gtk_entry_new();
    gtk_editable_set_text(GTK_EDITABLE(app->entry_user), "auralis");

    GtkWidget *lbl_p = gtk_label_new("Password:");
    gtk_widget_set_halign(lbl_p, GTK_ALIGN_END);
    app->entry_pass = gtk_entry_new();
    gtk_entry_set_visibility(GTK_ENTRY(app->entry_pass), FALSE);

    GtkWidget *chk_show_pass = gtk_check_button_new_with_label("Show Password");
    g_signal_connect(chk_show_pass, "toggled", G_CALLBACK(on_show_password_toggled), app);

    GtkWidget *lbl_h = gtk_label_new("Hostname:");
    gtk_widget_set_halign(lbl_h, GTK_ALIGN_END);
    app->entry_host = gtk_entry_new();
    gtk_editable_set_text(GTK_EDITABLE(app->entry_host), "auralis");

    gtk_grid_attach(GTK_GRID(grid), lbl_u, 0, 0, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->entry_user, 1, 0, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), lbl_p, 0, 1, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->entry_pass, 1, 1, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), chk_show_pass, 1, 2, 1, 1);

    GtkWidget *lbl_confirm = gtk_label_new("Confirm Password:");
    gtk_widget_set_halign(lbl_confirm, GTK_ALIGN_END);
    app->entry_pass_confirm = gtk_entry_new();
    gtk_entry_set_visibility(GTK_ENTRY(app->entry_pass_confirm), FALSE);
    gtk_grid_attach(GTK_GRID(grid), lbl_confirm, 0, 3, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->entry_pass_confirm, 1, 3, 1, 1);

    gtk_grid_attach(GTK_GRID(grid), lbl_h, 0, 4, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->entry_host, 1, 4, 1, 1);
    gtk_box_append(GTK_BOX(box_target), grid);

    /* Buttons */
    GtkWidget *btn_box_2 = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
    gtk_widget_set_halign(btn_box_2, GTK_ALIGN_END);
    gtk_widget_set_margin_top(btn_box_2, 16);

    GtkWidget *btn_back = gtk_button_new_with_label("← Back");
    gtk_widget_add_css_class(btn_back, "btn-secondary");
    g_signal_connect(btn_back, "clicked", G_CALLBACK(on_back_clicked), app);

    GtkWidget *btn_install = gtk_button_new_with_label("Install AuralisOS Now");
    gtk_widget_add_css_class(btn_install, "btn-primary");
    g_signal_connect(btn_install, "clicked", G_CALLBACK(on_install_now_clicked), app);

    gtk_box_append(GTK_BOX(btn_box_2), btn_back);
    gtk_box_append(GTK_BOX(btn_box_2), btn_install);
    gtk_box_append(GTK_BOX(box_target), btn_box_2);

    gtk_stack_add_named(GTK_STACK(app->stack), box_target, "target");

    /* --------------------------------------------------------------------------
     * Page 3: Progress
     * -------------------------------------------------------------------------- */
    GtkWidget *box_prog = gtk_box_new(GTK_ORIENTATION_VERTICAL, 20);
    gtk_widget_set_margin_start(box_prog, 48);
    gtk_widget_set_margin_end(box_prog, 48);
    gtk_widget_set_margin_top(box_prog, 64);
    gtk_widget_set_valign(box_prog, GTK_ALIGN_CENTER);

    GtkWidget *lbl_prog_hdr = gtk_label_new("Installing AuralisOS...");
    gtk_widget_add_css_class(lbl_prog_hdr, "installer-title");
    gtk_box_append(GTK_BOX(box_prog), lbl_prog_hdr);

    app->spinner = gtk_spinner_new();
    gtk_widget_set_size_request(app->spinner, 48, 48);
    gtk_box_append(GTK_BOX(box_prog), app->spinner);

    app->progress_bar = gtk_progress_bar_new();
    gtk_widget_set_size_request(app->progress_bar, -1, 14);
    gtk_widget_add_css_class(app->progress_bar, "custom-progress");
    gtk_box_append(GTK_BOX(box_prog), app->progress_bar);

    app->lbl_status = gtk_label_new("Preparing target drive...");
    gtk_widget_add_css_class(app->lbl_status, "status-text");
    gtk_box_append(GTK_BOX(box_prog), app->lbl_status);

    gtk_stack_add_named(GTK_STACK(app->stack), box_prog, "progress");

    /* --------------------------------------------------------------------------
     * Page 4: Complete / Success
     * -------------------------------------------------------------------------- */
    GtkWidget *box_comp = gtk_box_new(GTK_ORIENTATION_VERTICAL, 20);
    gtk_widget_set_margin_start(box_comp, 48);
    gtk_widget_set_margin_end(box_comp, 48);
    gtk_widget_set_margin_top(box_comp, 64);
    gtk_widget_set_valign(box_comp, GTK_ALIGN_CENTER);

    GtkWidget *lbl_comp_hdr = gtk_label_new("🎉 Installation Complete!");
    gtk_widget_add_css_class(lbl_comp_hdr, "installer-title");
    gtk_box_append(GTK_BOX(box_comp), lbl_comp_hdr);

    GtkWidget *lbl_comp_msg = gtk_label_new(
        "AuralisOS has been installed successfully.\n"
        "You can restart your machine now to boot into your new operating system,\n"
        "or continue exploring the Live desktop.");
    gtk_label_set_justify(GTK_LABEL(lbl_comp_msg), GTK_JUSTIFY_CENTER);
    gtk_widget_add_css_class(lbl_comp_msg, "installer-subtitle");
    gtk_box_append(GTK_BOX(box_comp), lbl_comp_msg);

    GtkWidget *btn_box_3 = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 16);
    gtk_widget_set_halign(btn_box_3, GTK_ALIGN_CENTER);
    gtk_widget_set_margin_top(btn_box_3, 24);

    GtkWidget *btn_stay = gtk_button_new_with_label("Stay in Live Desktop");
    gtk_widget_add_css_class(btn_stay, "btn-secondary");
    g_signal_connect(btn_stay, "clicked", G_CALLBACK(on_try_live_clicked), app);

    GtkWidget *btn_reboot = gtk_button_new_with_label("Restart Computer Now ↻");
    gtk_widget_add_css_class(btn_reboot, "btn-primary");
    g_signal_connect(btn_reboot, "clicked", G_CALLBACK(on_reboot_clicked), app);

    gtk_box_append(GTK_BOX(btn_box_3), btn_stay);
    gtk_box_append(GTK_BOX(btn_box_3), btn_reboot);
    gtk_box_append(GTK_BOX(box_comp), btn_box_3);

    gtk_stack_add_named(GTK_STACK(app->stack), box_comp, "complete");

    /* Show window */
    gtk_window_present(GTK_WINDOW(app->window));
}

int main(int argc, char *argv[]) {
    /* If already installed and invoked without explicit arguments, do not autostart */
    if (access("/etc/auralis/installed", F_OK) == 0 && argc < 2) {
        return 0;
    }

    GtkApplication *app = gtk_application_new("org.auralis.installer", G_APPLICATION_DEFAULT_FLAGS);
    g_signal_connect(app, "activate", G_CALLBACK(activate), NULL);
    int status = g_application_run(G_APPLICATION(app), argc, argv);
    g_object_unref(app);
    return status;
}
