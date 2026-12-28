/// <summary>„Test aus dem Debug-Halt anlegen …“ in der IDE: Ablauf vom Halt bis zum eingetragenen Test.</summary>
/// <remarks>
/// „Test aus dem Debug-Halt anlegen …“ (#1873) in der IDE: Ablauf vom Halt bis
/// zum eingetragenen Test.
///   1. Rahmen des Halts von IAtlasDebugStopSource (Modul Debugger, über die
///      Registry; ohne Debugger eine Meldung).
///   2. atlas.server.testFromDebugStop "describe": Methode, Parameter, Felder.
///   3. Werte: Im aktuellen Rahmen wertet der Debugger Parameter und Felder
///      (Self.FName, mit tests.fromDebugStop.fields) aus, mit Gettern nur bei
///      tests.fromDebugStop.properties; in einem tieferen Rahmen kommen nur die
///      Parameter aus der Kopfzeile des Aufrufstacks.
///   4. "describe" mit den Werten: Literale, TODO, vorgeschlagener Name.
///   5. Dialog (TAtlasTestsHost.Dialogs.FromDebugStop), dann "create": WorkspaceEdit in
///      einem Schritt anwenden (auch neue Testunit samt .dpr/.dproj) und zum
///      Test springen.
/// Den Server fragt das Modul nebenläufig über TAtlasIdeHost; Antworten kommen
/// nur, solange der Scope des Moduls offen ist (Regel 3).</remarks>
unit Atlas.IDE.Tests.Testing.FromDebugStopCommand;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.DebugStop;

type
  TAtlasIdeTestFromDebug = class
  public const
    /// <summary>Kennung des Befehls; die Exception-Leiste des Debuggers ruft ihn darüber auf.</summary>
    cCommand = cAtlasTestFromDebugStopCommand;
  public
    /// <summary>Befehl sichtbar: Einstellung an und ein Modul liefert den Halt.</summary>
    class function Visible: Boolean; static;
    /// <summary>Ablauf starten; Meldungen in der Meldungsansicht.</summary>
    class procedure Run(const AScope: IAtlasModuleScope); static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Tests.Testing.FromDebugStop,
  Atlas.IDE.Tests.Testing.Host,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Tests.Testing.Settings,
  Atlas.IDE.Tests.Testing.Texts,
  Atlas.IDE.Tests.Testing.Contract.FromDebugStop;

const
  cTimeoutMs = 30000;

type
  /// <summary>Was zwischen den Antworten des Servers mitläuft.</summary>
  TStopRun = record
    Scope: IAtlasModuleScope;
    Frame: TAtlasDebugStopFrame;
    Uri: string;
    Line: Integer;
    Choice: TAtlasStopChoice;
    Description: TAtlasStopDescription;
  end;

/// <summary>Quelle des Halts aus der Registry; nil ohne Modul.</summary>
function StopSource: IAtlasDebugStopSource;
begin
  TAtlasTestsHost.FirstContribution(IAtlasDebugStopSource, Result);
end;

procedure Fail(const AReason: string);
begin
  TAtlasTestsHost.Warning(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsFromDebugFailed, [AReason]));
end;

function NoAnswer: string;
begin
  Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsFromDebugNoAnswer);
end;

/// <summary>Befehl des Servers im Hintergrund; ADone im Hauptthread, solange der Scope offen ist.</summary>
procedure Ask(const ARun: TStopRun; const AMode: string; const ADone: TProc<string>);
begin
  if not TAtlasTestsHost.RunServerCommandAsync(ARun.Scope, TAtlasFeature.Generate,
    TAtlasTestFromDebugStop.cServerCommand, TAtlasTestFromDebugStop.Arguments(ARun.Uri, ARun.Line, AMode,
    ARun.Description, ARun.Choice), cTimeoutMs, ADone) then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsFromDebugBusy));
  end;
end;

/// <summary>Werte der Zeilen vom Debugger bzw. aus der Kopfzeile.</summary>
procedure ReadValues(var ARun: TStopRun);
var
  mSource: IAtlasDebugStopSource;
  mIndex: Integer;
  mText: string;
begin
  mSource := StopSource;
  if (mSource = nil) or not ARun.Frame.Current then
  begin
    TAtlasTestFromDebugStop.TakeArguments(ARun.Description,
      TAtlasTestFromDebugStop.HeaderArguments(ARun.Frame.Header));
    Exit;
  end;
  for mIndex := 0 to High(ARun.Description.Rows) do
  begin
    if ARun.Description.Rows[mIndex].Field and not TAtlasTestingSettings.Current.TestsFromDebugStopFields then
    begin
      Continue;
    end;
    if mSource.Evaluate(TAtlasTestFromDebugStop.Expression(ARun.Description.Rows[mIndex]),
      TAtlasTestingSettings.Current.TestsFromDebugStopProperties, mText) then
    begin
      ARun.Description.Rows[mIndex].Text := mText;
    end;
  end;
end;

/// <summary>Eingetragenen Test zeigen.</summary>
procedure ShowTest(const ACreated: TAtlasStopCreated);
var
  mFileName: string;
  mLine: Integer;
begin
  mFileName := TLspSession.UriToPath(ACreated.Uri);
  mLine := TAtlasTestFromDebugStop.TestLine(TAtlasTestsHost.CurrentText(mFileName), ACreated.Fixture,
    ACreated.TestName);
  TAtlasTestsHost.Message(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsFromDebugCreated, [ACreated.TestName,
    ExtractFileName(mFileName)]));
  if mLine >= 0 then
  begin
    TAtlasIdeNavigation.GoToLocation(mFileName, mLine, 0);
  end;
end;

/// <summary>Antwort auf "create": Edit anwenden und hinspringen.</summary>
procedure Created(const AJson: string);
var
  mCreated: TAtlasStopCreated;
  mValue: TJSONValue;
  mEdit: TLspWorkspaceEdit;
  mError: string;
begin
  mCreated := TAtlasTestFromDebugStop.ReadCreated(AJson, NoAnswer);
  if mCreated.Reason <> '' then
  begin
    Fail(mCreated.Reason);
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(AJson);
  try
    mEdit := TLspWorkspaceEditReader.FromJson((mValue as TJSONObject).GetValue('edit'));
  finally
    mValue.Free;
  end;
  mError := TAtlasTestsHost.ApplyEdit(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsFromDebugTitle)).Error;
  if mError <> '' then
  begin
    Fail(mError);
    Exit;
  end;
  ShowTest(mCreated);
end;

/// <summary>Zweite Antwort auf "describe": Dialog, dann "create".</summary>
function Described(const ARun: TStopRun): TProc<string>;
begin
  Result :=
    procedure(AJson: string)
    var
      mRun: TStopRun;
    begin
      mRun := ARun;
      mRun.Description := TAtlasTestFromDebugStop.ReadDescription(AJson, NoAnswer);
      if mRun.Description.Reason <> '' then
      begin
        Fail(mRun.Description.Reason);
        Exit;
      end;
      TAtlasTestFromDebugStop.KeepValues(mRun.Description, ARun.Description);
      TAtlasTestFromDebugStop.Preselect(mRun.Description);
      if not TAtlasTestsHost.Dialogs.FromDebugStop(mRun.Description, mRun.Choice,
        ExtractFileName(mRun.Frame.FileName) + ':' + IntToStr(mRun.Frame.Line)) then
      begin
        Exit;
      end;
      Ask(mRun, TAtlasTestFromDebugStop.cModeCreate,
        procedure(ACreated: string)
        begin
          Created(ACreated);
        end);
    end;
end;

/// <summary>Erste Antwort auf "describe": Werte lesen und noch einmal fragen.</summary>
function Located(const ARun: TStopRun): TProc<string>;
begin
  Result :=
    procedure(AJson: string)
    var
      mRun: TStopRun;
      mIndex: Integer;
    begin
      mRun := ARun;
      mRun.Description := TAtlasTestFromDebugStop.ReadDescription(AJson, NoAnswer);
      if mRun.Description.Reason <> '' then
      begin
        Fail(mRun.Description.Reason);
        Exit;
      end;
      ReadValues(mRun);
      // Alle gelesenen Werte schicken, damit der Server zu jedem Literal bzw. TODO sagt.
      for mIndex := 0 to High(mRun.Description.Rows) do
      begin
        mRun.Description.Rows[mIndex].Chosen := mRun.Description.Rows[mIndex].Text <> '';
      end;
      Ask(mRun, TAtlasTestFromDebugStop.cModeDescribe, Described(mRun));
    end;
end;

{ TAtlasIdeTestFromDebug }

class function TAtlasIdeTestFromDebug.Visible: Boolean;
begin
  Result := TAtlasTestingSettings.Current.TestsFromDebugStop and (StopSource <> nil);
end;

class procedure TAtlasIdeTestFromDebug.Run(const AScope: IAtlasModuleScope);
var
  mRun: TStopRun;
  mSource: IAtlasDebugStopSource;
begin
  mSource := StopSource;
  if mSource = nil then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsFromDebugNoSource));
    Exit;
  end;
  mRun := Default(TStopRun);
  if not mSource.StopFrame(mRun.Frame) then
  begin
    TAtlasTestsHost.Warning(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsFromDebugNotStopped));
    Exit;
  end;
  if TAtlasTestsHost.ActiveSession = nil then
  begin
    Fail(NoAnswer);
    Exit;
  end;
  mRun.Scope := AScope;
  mRun.Uri := TLspSession.PathToUri(mRun.Frame.FileName);
  mRun.Line := mRun.Frame.Line - 1;
  mRun.Choice.ExceptionClass := mRun.Frame.ExceptionClass;
  mRun.Choice.Raises := mRun.Frame.ExceptionClass <> '';
  mRun.Choice.MaxArray := TAtlasTestingSettings.Current.TestsFromDebugStopMaxArray;
  mRun.Choice.StoppedAt := FormatDateTime('yyyy-mm-dd hh:nn', Now, TFormatSettings.Invariant);
  Ask(mRun, TAtlasTestFromDebugStop.cModeDescribe, Located(mRun));
end;

end.
