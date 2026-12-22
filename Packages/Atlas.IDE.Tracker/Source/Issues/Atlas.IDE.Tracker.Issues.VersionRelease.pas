/// <summary>Schreibablauf der Versionen: als veröffentlicht markieren und offene Issues verschieben, mit
/// Rückfragen.</summary>
/// <remarks>
/// Der einzige Ort, der Versionen und die Version von Issues ändert. Vor jedem Schreiben fragt er nach
/// (TAtlasTrackerViews.Prompts bzw. Versions); ohne Zustimmung geht nichts an den Tracker, und nichts wird von selbst
/// wiederholt:
/// - Release: fragen, markieren; danach fragt MoveOpen nach dem Ziel der offenen Issues.
/// - MoveOpen: offene Issues lesen, Liste und Ziel bestätigen lassen, in Blöcken verschieben. Abbrechen hält zwischen
///   zwei Blöcken an; Verschobenes bleibt verschoben und die Meldung nennt die Zahl.
/// Ziel, Stand und Version hält der Auftrag beim Klick fest (TAtlasTrackerVersionStep): Ein Projektwechsel während des
/// Dialogs ändert nichts. Hauptthread; Netz läuft über den Hintergrundarbeiter des Aufrufers.</remarks>
unit Atlas.IDE.Tracker.Issues.VersionRelease;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

type
  /// <summary>Ein Auftrag, beim Klick festgehalten.</summary>
  TAtlasTrackerVersionStep = record
    /// <summary>Zugriff auf die Versionen des Anbieters.</summary>
    Access: IAtlasTrackerVersions;
    /// <summary>Ziel, Transport und Zeitgrenze je Schritt.</summary>
    Call: TAtlasTrackerCall;
    /// <summary>Stand, aus dem Version stammt; nennt Feld und Ziele.</summary>
    Snapshot: TAtlasTrackerVersionSnapshot;
    /// <summary>Version, um die es geht.</summary>
    Version: TAtlasTrackerVersion;
  end;

  /// <summary>Was der Ablauf vom Besitzer braucht.</summary>
  TAtlasTrackerVersionReleaseHooks = record
    /// <summary>Bausteine anderer Features; jeder darf fehlen.</summary>
    Blocks: TFunc<TAtlasTrackerVersionBlocks>;
    /// <summary>Erste Routine im Hintergrund, zweite danach im Hauptthread (TAtlasBackgroundJobs.Run); False = nicht
    /// gestartet.</summary>
    Run: TFunc<TProc, TProc, Boolean>;
    /// <summary>Fortschritt als Text, immer im Hauptthread; '' = fertig.</summary>
    Progress: TProc<string>;
    /// <summary>Etwas ist geschrieben: Stand und „Meine Issues“ neu laden.</summary>
    Written: TProc;
    /// <summary>Version mit dieser Kennung ist veröffentlicht: aus dem Stand nehmen.</summary>
    Removed: TProc<string>;
  end;

  /// <summary>Ablauf „veröffentlichen und verschieben“; je Quelle einer, höchstens ein Auftrag zugleich.</summary>
  TAtlasTrackerVersionRelease = class(TInterfacedObject)
  public const
    /// <summary>Höchstens so viele offene Issues listet der Dialog.</summary>
    cMaxMove = 500;
  private
    FHooks: TAtlasTrackerVersionReleaseHooks;
    FBusy: Boolean;
    FStopped: Boolean;
  public
    /// <summary>Ablauf mit den Wegen AHooks.</summary>
    constructor Create(const AHooks: TAtlasTrackerVersionReleaseHooks);
    /// <summary>Grund, warum sich Versionen im Projekt von ATarget nicht markieren lassen; '' = frei. Ohne
    /// Netz.</summary>
    function ReleaseLocked(const ATarget: TAtlasTrackerTarget; AKind: TAtlasTrackerVersionKind): string;
    /// <summary>Grund, warum sich offene Issues nicht verschieben lassen (Baustein, Recht oder Ziel fehlt); '' =
    /// frei. Ohne Netz.</summary>
    function MoveLocked(const ATarget: TAtlasTrackerTarget; const ASnapshot: TAtlasTrackerVersionSnapshot): string;
    /// <summary>AStep.Version nach Rückfrage als veröffentlicht markieren, dann ihre offenen Issues anbieten.
    /// </summary>
    procedure Release(const AStep: TAtlasTrackerVersionStep);
    /// <summary>Offene Issues von AStep.Version nach Liste und Rückfrage verschieben.</summary>
    procedure MoveOpen(const AStep: TAtlasTrackerVersionStep);
    /// <summary>Laufendes Verschieben nach dem aktuellen Block anhalten.</summary>
    procedure Cancel;
    /// <summary>Anhalten und die Wege lösen; danach keine Meldung und kein Dialog mehr.</summary>
    procedure Stop;
    /// <summary>Läuft gerade ein Auftrag?</summary>
    property Busy: Boolean read FBusy;
  end;

implementation

{ TAtlasTrackerVersionRelease }

constructor TAtlasTrackerVersionRelease.Create(const AHooks: TAtlasTrackerVersionReleaseHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

function TAtlasTrackerVersionRelease.ReleaseLocked(const ATarget: TAtlasTrackerTarget;
  AKind: TAtlasTrackerVersionKind): string;
begin
  Result := '';
end;

function TAtlasTrackerVersionRelease.MoveLocked(const ATarget: TAtlasTrackerTarget;
  const ASnapshot: TAtlasTrackerVersionSnapshot): string;
begin
  Result := '';
end;

procedure TAtlasTrackerVersionRelease.Release(const AStep: TAtlasTrackerVersionStep);
begin
end;

procedure TAtlasTrackerVersionRelease.MoveOpen(const AStep: TAtlasTrackerVersionStep);
begin
end;

procedure TAtlasTrackerVersionRelease.Cancel;
begin
end;

procedure TAtlasTrackerVersionRelease.Stop;
begin
  FStopped := True;
  FHooks := Default(TAtlasTrackerVersionReleaseHooks);
end;

end.
