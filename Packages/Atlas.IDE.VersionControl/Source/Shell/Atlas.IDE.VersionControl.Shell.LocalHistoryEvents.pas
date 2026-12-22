/// <summary>Meldet den lokalen Verlauf bei Base an: Speichern, Testläufe, Umbauten und beendete Compilerläufe.
/// </summary>
/// <remarks>
/// #4005: Jede Anmeldung läuft über den Scope des Moduls und wird mit Stop wieder gelöst (Regel 4). Beendete
/// Compilerläufe kommen erst nach der Meldung der IDE an, damit der Build nicht wartet. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.LocalHistoryEvents;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.VersionControl.LocalHistory.Recorder;

type
  /// <summary>Verbindet die Ereignisse der IDE mit dem Aufzeichner.</summary>
  TAtlasVcsShellLocalHistoryEvents = class
  public
    /// <summary>Meldet ab jetzt über AScope, was geschieht, an ARecorder. AUtcNow: Uhrzeit.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const ARecorder: IAtlasLocalHistoryRecorder;
      const AUtcNow: TFunc<TDateTime>); static;
    /// <summary>Löst alle Anmeldungen; auch schon Eingereihtes kommt nicht mehr an.</summary>
    class procedure Stop; static;
    /// <summary>Takt: Marke zu einem Compilerlauf, dessen Ende die IDE nicht gemeldet hat. ABusy: Der Compiler läuft
    /// noch.</summary>
    class procedure Tick(ABusy: Boolean); static;
  end;

implementation

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.FinishedDeferral,
  Atlas.Plugin.Build.FinishedListener,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Platform.EditorStrings,
  Atlas.IDE.VersionControl.LocalHistory.Adapters.Events;

const
  /// <summary>Stelle für den alten Namen im Aktionsnamen beim Umbenennen.</summary>
  cNamePlace = '%s';

var
  /// <summary>nil, solange nichts angemeldet ist.</summary>
  GEvents: TAtlasLocalHistoryEvents;
  /// <summary>Hält GEvents.</summary>
  GSaves: IAtlasFollowsSaves;
  GRegistrations: TArray<IAtlasRegistration>;

/// <summary>Anfang der Aktionsnamen beim Umbenennen („Umbenennen: “).</summary>
function RenamePrefix: string;
begin
  Result := TAtlasEditorServiceStrings.Text(TAtlasEditorServiceTextId.UndoActionRename);
  Result := Copy(Result, 1, Pos(cNamePlace, Result) - 1);
end;

/// <summary>Reicht beendete Projekte an die Ereignisse; nach Stop kommt nichts mehr an.</summary>
function FinishedSink: TAtlasCompileFinishedSink;
begin
  Result :=
    procedure(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean)
    begin
      if GEvents <> nil then
      begin
        GEvents.ProjectFinished(AProject, ASucceeded);
      end;
    end;
end;

/// <summary>Hörer auf beendete Compilerläufe; die Arbeit beginnt erst nach der Meldung der IDE.</summary>
function FinishedListener: IAtlasCompileFinishedListener;
var
  mTarget, mSink: TAtlasCompileFinishedSink;
begin
  mTarget := FinishedSink();
  mSink := TAtlasCompileFinishedDeferral.Wrap(TAtlasFeature.LocalHistory, mTarget);
  Result := TAtlasCompileFinishedForwarder.Create(mSink);
end;

{ TAtlasVcsShellLocalHistoryEvents }

class procedure TAtlasVcsShellLocalHistoryEvents.Start(const AScope: IAtlasModuleScope;
  const ARecorder: IAtlasLocalHistoryRecorder; const AUtcNow: TFunc<TDateTime>);
var
  mTests: IAtlasTestsListener;
  mEdits: IAtlasCodeEditsListener;
  mFinished: IAtlasCompileFinishedListener;
begin
  GEvents := TAtlasLocalHistoryEvents.Create(ARecorder, RenamePrefix, AUtcNow);
  // Erst in Variablen: direkt als Argument übergeben würde das Objekt nie freigegeben.
  GSaves := GEvents;
  mTests := GEvents;
  mEdits := GEvents;
  mFinished := FinishedListener;
  GRegistrations := TArray<IAtlasRegistration>.Create(AScope.Provide(IAtlasFollowsSaves, GSaves),
    AScope.Provide(IAtlasTestsListener, mTests), AScope.Provide(IAtlasCodeEditsListener, mEdits),
    AScope.Provide(IAtlasCompileFinishedListener, mFinished));
end;

class procedure TAtlasVcsShellLocalHistoryEvents.Stop;
var
  mRegistration: IAtlasRegistration;
begin
  for mRegistration in GRegistrations do
  begin
    mRegistration.Revoke;
  end;
  GRegistrations := nil;
  GEvents := nil;
  GSaves := nil;
end;

class procedure TAtlasVcsShellLocalHistoryEvents.Tick(ABusy: Boolean);
begin
  if GEvents <> nil then
  begin
    GEvents.Tick(ABusy);
  end;
end;

end.
