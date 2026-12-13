// View models for the window. They only hold what the screen shows; all logic stays in
// PowerShell. Kept to C# 5 so the compiler built into Windows PowerShell can build it.

using System;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.InteropServices;

namespace Debloater.Ui
{
    public class Observable : INotifyPropertyChanged
    {
        public event PropertyChangedEventHandler PropertyChanged;

        protected void Raise(string name)
        {
            PropertyChangedEventHandler handler = PropertyChanged;
            if (handler != null) handler(this, new PropertyChangedEventArgs(name));
        }
    }

    // What an icon needs: a picture, and a glyph that stands in when there is none.
    public class IconVm : Observable
    {
        public string Glyph { get; set; }
        // Typed as object so this file does not need to reference the WPF assemblies.
        public object Icon { get; set; }
        public bool HasIcon { get { return Icon != null; } }
    }

    // One thing the tool can change: an app to remove or a setting to switch off.
    // It is also a tile that stands for several such changes: the tile's own tick then
    // stands for all of them, and opening it shows each with a tick of its own.
    public class ItemVm : Observable
    {
        // Raised when a person ticks or unticks any item. For a tile that holds several
        // changes it is raised once, by the tile, after all of them were set.
        public static event EventHandler AnySelectionChanged;

        public ItemVm()
        {
            Parts = new ObservableCollection<ItemVm>();
            DoneParts = new ObservableCollection<ItemVm>();
        }

        public string Id { get; set; }
        public string Title { get; set; }
        public string Description { get; set; }
        public string Details { get; set; }
        public string StateText { get; set; }
        public bool NeedsAdmin { get; set; }
        public bool Recommended { get; set; }
        public string AdminText { get; set; }
        public string RecommendedText { get; set; }
        public string DetailsLabel { get; set; }

        // What a change inside a tile touches: the name of a setting, a service or a task.
        public string Hint { get; set; }
        // A word of caution in a box, such as "Back on", and what it means.
        public string Flag { get; set; }
        public string FlagTip { get; set; }
        public bool HasFlag { get { return !string.IsNullOrEmpty(Flag); } }

        public bool HasDescription { get { return !string.IsNullOrEmpty(Description); } }

        // True for a change that is in place already: there is nothing to tick.
        public bool IsDone { get; set; }

        // ---- What only a tile has.

        // Its picture. Typed as object so this file does not need the WPF assemblies.
        public object Icon { get; set; }
        // A few words for what ticking it comes to, such as "Required only".
        public string OutText { get; set; }
        // What stands there once every change in it is in place.
        public string DoneText { get; set; }
        // "{0} of {1} changes", for when only some are ticked.
        public string PartsSomeFormat { get; set; }
        // What the small button that opens it is called.
        public string OpenTip { get; set; }
        // The level it belongs to, and how deep that goes: one, two or three dots.
        public string LevelText { get; set; }
        public bool Dot2 { get; set; }
        public bool Dot3 { get; set; }

        // The changes in this tile that can still be made, and the ones in place already.
        public ObservableCollection<ItemVm> Parts { get; private set; }
        public ObservableCollection<ItemVm> DoneParts { get; private set; }
        public bool HasParts { get { return Parts.Count > 0; } }

        public void AddPart(ItemVm part)
        {
            Parts.Add(part);
            part.PropertyChanged += OnPartChanged;
        }

        void OnPartChanged(object sender, PropertyChangedEventArgs e)
        {
            if (e.PropertyName != "IsSelected") return;
            Raise("Check");
            Raise("StatusText");
        }

        int TickedParts()
        {
            int count = 0;
            foreach (ItemVm part in Parts) if (part.IsSelected) count++;
            return count;
        }

        // The line under a tile's name.
        public string StatusText
        {
            get
            {
                if (IsDone) return DoneText;
                if (HasFlag) return Flag;
                int ticked = TickedParts();
                if (ticked > 0 && ticked < Parts.Count && !string.IsNullOrEmpty(PartsSomeFormat))
                    return string.Format(PartsSomeFormat, ticked, Parts.Count);
                return OutText;
            }
        }

        // The tick: on, off, or in between when only some of a tile's changes are ticked.
        public bool? Check
        {
            get
            {
                if (Parts.Count == 0) return selected;
                int ticked = TickedParts();
                if (ticked == 0) return false;
                if (ticked == Parts.Count) return true;
                return null;
            }
            set
            {
                bool on = value == true;
                if (Parts.Count == 0) { IsSelected = on; return; }
                foreach (ItemVm part in Parts) part.SetSelectedQuietly(on);
                Raise("Check");
                Raise("StatusText");
                EventHandler handler = AnySelectionChanged;
                if (handler != null) handler(this, EventArgs.Empty);
            }
        }

        bool selected;
        public bool IsSelected
        {
            get { return selected; }
            set
            {
                if (selected == value) return;
                selected = value;
                Raise("IsSelected");
                Raise("Check");
                EventHandler handler = AnySelectionChanged;
                if (handler != null) handler(this, EventArgs.Empty);
            }
        }

        // Changes the tick from code without announcing it, for bulk updates.
        public void SetSelectedQuietly(bool value)
        {
            if (selected == value) return;
            selected = value;
            Raise("IsSelected");
            Raise("Check");
        }

        bool expanded;
        public bool IsExpanded
        {
            get { return expanded; }
            set { if (expanded == value) return; expanded = value; Raise("IsExpanded"); }
        }
    }

    public class GroupVm
    {
        public GroupVm() { Items = new ObservableCollection<ItemVm>(); NoteSpan = 1; }
        public string Title { get; set; }
        public string CountText { get; set; }
        // A line that says what the catch of this group is, in three pieces so that the
        // middle one can stand out. Empty hides the line.
        public string Note { get; set; }
        public string NoteStrong { get; set; }
        public string NoteTail { get; set; }
        public bool HasNote { get { return !string.IsNullOrEmpty(Note) || !string.IsNullOrEmpty(NoteStrong); } }
        // On a page of tiles: how deep this level goes, shown as one, two or three dots,
        // and where the note stands. Beside the tiles when the last row has room for it,
        // from column NoteColumn across NoteSpan columns; above them otherwise.
        public bool HasDots { get; set; }
        public bool Dot2 { get; set; }
        public bool Dot3 { get; set; }
        public int NoteColumn { get; set; }
        public int NoteSpan { get; set; }
        public bool NoteBeside { get; set; }
        public bool NoteAbove { get { return HasNote && !NoteBeside; } }
        public ObservableCollection<ItemVm> Items { get; private set; }
    }

    // One change in the proof list: its name, what Windows says about it right now, and
    // whether that is the way the tool would set it.
    public class ProofLineVm
    {
        public string Title { get; set; }
        public string Value { get; set; }
        // Every single thing behind the change, one to a line, for the pointer to show.
        public string Tip { get; set; }
        public bool Ok { get; set; }
        // True under a heading with a picture, so that the line starts under its name.
        public bool Indent { get; set; }
    }

    // A heading of the proof list with the changes under it.
    public class ProofGroupVm
    {
        public ProofGroupVm() { Lines = new ObservableCollection<ProofLineVm>(); }
        public string Title { get; set; }
        public object Icon { get; set; }
        public bool HasIcon { get { return Icon != null; } }
        // "3 of 4", and whether that is all of them.
        public string CountText { get; set; }
        public bool AllOk { get; set; }
        public ObservableCollection<ProofLineVm> Lines { get; private set; }
    }

    // A page's icon and name, for the top bar buttons and the heading of the page.
    public class NavVm : IconVm
    {
        public string Id { get; set; }

        string title;
        public string Title { get { return title; } set { title = value; Raise("Title"); } }
    }

    // One area's row on the overview.
    public class AreaVm : IconVm
    {
        public AreaVm() { Chip = ""; ChipKind = ""; }
        public string Id { get; set; }
        public string Title { get; set; }
        public string Summary { get; set; }
        // The small box at the end of the row, such as "23 / 43". Empty hides it.
        public string Chip { get; set; }
        // "" for a plain count, "quiet" when nothing is ticked, "done" for something achieved.
        public string ChipKind { get; set; }
    }

    // One area's card on the debloating screen. It comes forward while that area is
    // being worked on and gets a tick when it is finished.
    public class LaneVm : IconVm
    {
        public string Id { get; set; }
        public string Title { get; set; }
        public string TotalText { get; set; }
        public int Total { get; set; }
        public int Count { get; set; }

        string countText = "0";
        public string CountText { get { return countText; } set { countText = value; Raise("CountText"); } }

        double progress;
        public double Progress { get { return progress; } set { progress = value; Raise("Progress"); } }

        string status = "";
        public string Status { get { return status; } set { status = value ?? ""; Raise("Status"); } }

        bool active;
        public bool IsActive { get { return active; } set { if (active == value) return; active = value; Raise("IsActive"); } }

        bool done;
        public bool IsDone { get { return done; } set { if (done == value) return; done = value; Raise("IsDone"); } }

        // Set when the area finished but something in it failed or was skipped.
        bool problem;
        public bool HasProblem { get { return problem; } set { if (problem == value) return; problem = value; Raise("HasProblem"); } }
    }

    // One line of the "just done" list under the lanes: the newest is bright, older
    // ones fade as more arrive.
    public class FeedVm : Observable
    {
        public string Title { get; set; }
        public string Area { get; set; }
        // "ok", "failed" or "skipped"
        public string Kind { get; set; }

        double strength = 1;
        public double Strength { get { return strength; } set { strength = value; Raise("Strength"); } }
    }

    // One line of the confirmation sheet, with the icon of the area it is about.
    public class SummaryVm : IconVm
    {
        public string Text { get; set; }
        public string Note { get; set; }
    }

    public class NoteVm
    {
        public string Text { get; set; }
        public string Glyph { get; set; }
        // "info", "warning" or "success"
        public string Kind { get; set; }
    }

    // One line on the progress and result screens.
    public class StepVm : Observable
    {
        public string Id { get; set; }
        public string Title { get; set; }

        string message = "";
        public string Message { get { return message; } set { message = value ?? ""; Raise("Message"); } }

        // "pending", "running", "ok", "failed" or "skipped"
        string status = "pending";
        public string Status { get { return status; } set { status = value; Raise("Status"); } }

        string statusText = "";
        public string StatusText { get { return statusText; } set { statusText = value; Raise("StatusText"); } }
    }

    public class StatVm
    {
        public string Value { get; set; }
        public string Label { get; set; }
        // "ok", "failed" or "skipped"
        public string Kind { get; set; }
    }

    public class AppLinkVm
    {
        public string Name { get; set; }
        public string Family { get; set; }
        public string Tip { get; set; }
    }

    public class RunVm
    {
        public RunVm() { Apps = new ObservableCollection<AppLinkVm>(); }
        public string Dir { get; set; }
        public string Title { get; set; }
        public string Subtitle { get; set; }
        public bool HasSubtitle { get { return !string.IsNullOrEmpty(Subtitle); } }
        public bool CanUndo { get; set; }
        public string UndoText { get; set; }
        public string OpenText { get; set; }
        public string AppsLabel { get; set; }
        public bool HasApps { get { return Apps.Count > 0; } }
        public ObservableCollection<AppLinkVm> Apps { get; private set; }
    }

    // One option in a pick-one list on the Settings page.
    public class ChoiceVm : Observable
    {
        public string Id { get; set; }
        public string Title { get; set; }

        bool chosen;
        public bool IsChosen { get { return chosen; } set { if (chosen == value) return; chosen = value; Raise("IsChosen"); } }
    }

    // One selection in the list on the overview: its name, how many changes it would
    // tick on this PC, and whether it is the one in use. One that somebody saved can be
    // renamed, written to a file or deleted, so it carries a button for that.
    public class PickVm
    {
        public string Id { get; set; }
        public string Title { get; set; }
        public string Count { get; set; }
        public bool IsChosen { get; set; }
        public bool CanEdit { get; set; }
        public string EditTip { get; set; }
    }

    public static class Win32
    {
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
        static extern int SetCurrentProcessExplicitAppUserModelID(string appId);

        // Gives the window its own taskbar button and icon instead of PowerShell's.
        public static void SetAppId(string appId)
        {
            try { SetCurrentProcessExplicitAppUserModelID(appId); } catch { }
        }

        [DllImport("dwmapi.dll")]
        static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);

        // Asks Windows 11 for rounded corners and for a frame that matches a dark or a
        // light window. Older versions of Windows do not know these and ignore them.
        public static void SetWindowLook(IntPtr window, bool dark)
        {
            try
            {
                int round = 2;
                DwmSetWindowAttribute(window, 33, ref round, 4);
                int mode = dark ? 1 : 0;
                DwmSetWindowAttribute(window, 20, ref mode, 4);
            }
            catch { }
        }
    }
}
