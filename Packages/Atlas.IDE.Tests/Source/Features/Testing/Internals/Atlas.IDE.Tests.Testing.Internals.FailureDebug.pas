/// <summary>„Debuggen bis zum Fehlschlag“ in der IDE: Start des Tests mit dem Haltepunkt an der Zielzeile.</summary>
/// <remarks>
/// „Debuggen bis zum Fehlschlag“ (#2403) in der IDE, der Teil nach der Zielzeile
/// (Atlas.IDE.Tests.Testing.Internals.FailureBreak):
/// - Start: Atlas sagt, wenn der Haltepunkt an der ersten Anweisung steht (Ergebnis veraltet bzw. ohne Zeile), und
///   startet nur diesen Test bzw. Fall im Debugger (Testing.Internals.Debugger); der einmalige Haltepunkt
///   liegt auf der Zielzeile, bei einer Ausnahme in der Datei der obersten eigenen Stapelzeile. Er setzt keinen
///   zweiten, wo schon einer des Benutzers steht, und verschwindet nach dem Halt, am Ende und beim Abbruch.
/// - OwnUnits: die Units des Testprojekts einer Testunit, für den Stapel einer Ausnahme; die Marke der Code Lens
///   fragt erst danach, wenn ein Test mit einer Ausnahme rot ist.
/// - Wire: der Eintrag „Debuggen bis zum Fehlschlag (Zeile N)“ im Kontextmenü des Baums im Fenster „Atlas-Tests“ zum
///   gewählten roten Test; er fehlt, wenn „Test debuggen“ aus ist.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.FailureDebug;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Internals.FailureBreak,
  Atlas.IDE.Tests.Testing.Internals.HangActions,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  TAtlasIdeTestFailureDebug = class
  private
    /// <summary>Plan zum einzelnen gewählten roten Test bzw. Fall des Fensters (ASource: sein Stand); AFileName ist
    /// die Datei seiner Testunit. False sonst.</summary>
    class function Chosen(ATests: TAtlasIdeTests; const ASource: TAtlasTestHangSource; out AFileName: string;
      out APlan: TAtlasFailureBreak): Boolean; static;
  public
    /// <summary>Units des Testprojekts, das AFileName enthält; leer ohne Testprojekt.</summary>
    class function OwnUnits(const AFileName: string): TAtlasTestOwnUnits; static;
    /// <summary>APlan in der Testunit AFileName im Debugger starten; ATests und ADebugger gehören dem Aufrufer.
    /// </summary>
    class procedure Start(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger; const AFileName: string;
      const APlan: TAtlasFailureBreak); static;
    /// <summary>Einträge „Debuggen bis zum Fehlschlag“ in AHandlers zum gewählten roten Test des Fensters (ASource:
    /// sein Stand); ATests und ADebugger leben länger als die Einträge.</summary>
    class procedure Wire(var AHandlers: TAtlasTestsSeriesHandlers; ATests: TAtlasIdeTests;
      ADebugger: TAtlasIdeTestDebugger; const ASource: TAtlasTestHangSource); static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.Texts;

/// <summary>Die .pas-Dateien des Testprojekts AProject als Units.</summary>
function UnitsOf(const AProject: string): TArray<TAtlasTestUnitRef>;
var
  mFileName: string;
  mRef: TAtlasTestUnitRef;
begin
  Result := nil;
  for mFileName in TAtlasTestsHost.Ide.ModuleFiles(AProject) do
  begin
    if SameText(ExtractFileExt(mFileName), '.pas') then
    begin
      mRef.UnitName := ChangeFileExt(ExtractFileName(mFileName), '');
      mRef.FileName := mFileName;
      Result := Result + [mRef];
    end;
  end;
end;

{ TAtlasIdeTestFailureDebug }

class function TAtlasIdeTestFailureDebug.OwnUnits(const AFileName: string): TAtlasTestOwnUnits;
var
  mFileName: string;
begin
  mFileName := AFileName;
  Result :=
    function: TArray<TAtlasTestUnitRef>
    var
      mProject: string;
    begin
      Result := nil;
      mProject := TAtlasIdeTestProjects.ProjectByFile(mFileName);
      if mProject <> '' then
      begin
        Result := UnitsOf(mProject);
      end;
    end;
end;

class procedure TAtlasIdeTestFailureDebug.Start(ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger;
  const AFileName: string; const APlan: TAtlasFailureBreak);
var
  mNotice: string;
begin
  mNotice := TAtlasTestFailureBreak.Notice(APlan, APlan.Selection.Caption);
  if mNotice <> '' then
  begin
    ATests.Say(mNotice);
  end;
  ADebugger.Debug(AFileName, APlan.Selection);
end;

class function TAtlasIdeTestFailureDebug.Chosen(ATests: TAtlasIdeTests; const ASource: TAtlasTestHangSource;
  out AFileName: string; out APlan: TAtlasFailureBreak): Boolean;
var
  mFrame: IAtlasTestsExplorerView;
  mWindow: TAtlasTestHangView;
  mChosen: TArray<Integer>;
begin
  AFileName := '';
  APlan := Default(TAtlasFailureBreak);
  Result := False;
  mFrame := TAtlasTestsHost.ExplorerWindow.View;
  if mFrame = nil then
  begin
    Exit;
  end;
  mChosen := mFrame.SelectedNodes;
  mWindow := ASource();
  if (Length(mChosen) <> 1) or (mChosen[0] < 0) or (mChosen[0] > High(mWindow.Nodes)) then
  begin
    Exit;
  end;
  AFileName := mWindow.Nodes[mChosen[0]].FileName;
  Result := TAtlasTestFailureBreak.ForNode(mWindow.Units, mWindow.Nodes[mChosen[0]], ATests.Report.Cases,
    OwnUnits(AFileName), APlan);
end;

class procedure TAtlasIdeTestFailureDebug.Wire(var AHandlers: TAtlasTestsSeriesHandlers; ATests: TAtlasIdeTests;
  ADebugger: TAtlasIdeTestDebugger; const ASource: TAtlasTestHangSource);
var
  mTests: TAtlasIdeTests;
  mDebugger: TAtlasIdeTestDebugger;
  mSource: TAtlasTestHangSource;
begin
  mTests := ATests;
  mDebugger := ADebugger;
  mSource := ASource;
  AHandlers.OnDebugFailure :=
    procedure
    var
      mFileName: string;
      mFailure: TAtlasFailureBreak;
    begin
      if Chosen(mTests, mSource, mFileName, mFailure) then
      begin
        Start(mTests, mDebugger, mFileName, mFailure);
      end
      else
      begin
        mTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.FailureGone));
      end;
    end;
  AHandlers.FailureCaption :=
    function: string
    var
      mFileName: string;
      mFailure: TAtlasFailureBreak;
    begin
      Result := '';
      if TAtlasTestDebug.DebugWanted(TAtlasSettings.Current) and Chosen(mTests, mSource, mFileName, mFailure) then
      begin
        Result := TAtlasTestFailureBreak.Caption(mFailure);
      end;
    end;
end;

end.
