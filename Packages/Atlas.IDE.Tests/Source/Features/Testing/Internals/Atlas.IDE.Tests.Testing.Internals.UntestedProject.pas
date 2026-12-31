/// <summary>Befehl „Ungetestete Methoden des Projekts“: je Unit eine Zeile und je Methode eine anklickbare.</summary>
/// <remarks>
/// Befehl „Ungetestete Methoden des Projekts“ (#1783): fragt den laufenden
/// Server im Hintergrund (atlas/untestedMethods für das Projekt der Unit im
/// oberen Editor, Tiefe und private Methoden wie die Marke „getestet von“)
/// und schreibt je Unit eine Zeile und je ungetesteter Methode eine
/// anklickbare Zeile in die Meldungsansicht; die Units mit den meisten
/// ungetesteten Methoden zuerst. Gezählt werden Methoden, die ein Test
/// aufruft; das ist keine Abdeckungsmessung.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.UntestedProject;

interface

uses
  Atlas.IDE.Tests.Testing.Internals.Untested,
  Atlas.IDE.Tests.Testing.Internals.OutputCommand;

type
  /// <summary>Unterbau (Ausgabe, Scope, Stand der späten Antwort) in TAtlasIdeOutputCommand.</summary>
  TAtlasIdeUntestedProject = class(TAtlasIdeOutputCommand)
  private
    /// <summary>Antwort AJson lesen und ausgeben; ohne Antwort eine Meldung.</summary>
    procedure Answered(const AJson: string);
    /// <summary>Je Unit eine Zeile und je ungetesteter Methode eine anklickbare Zeile ausgeben.</summary>
    procedure Report(const AProject: TAtlasUntestedProject);
  public
    /// <summary>Befehl „Ungetestete Methoden des Projekts“.</summary>
    procedure Run;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Contract.Host,
  Atlas.IDE.Tests.Testing.Internals.Host;

const
  // Der Server begrenzt sich auf 60 s; etwas Luft für Index und Antwort.
  cTimeoutMs = 90000;

function UriToPath(AUri: string): string;
begin
  Result := TLspSessionJson.UriToPath(AUri);
end;

/// <summary>Unit im oberen Editor; '' ohne.</summary>
function TopUnit: string;
var
  mLine: Integer;
begin
  if not TAtlasTestsHost.Ide.TopEditor(Result, mLine) or not SameText(ExtractFileExt(Result), '.pas') then
  begin
    Result := '';
  end;
end;

{ TAtlasIdeUntestedProject }

procedure TAtlasIdeUntestedProject.Answered(const AJson: string);
var
  mProject: TAtlasUntestedProject;
begin
  FState.Busy := False;
  if (AJson = '') or not TAtlasUntested.FromJson(AJson, UriToPath, mProject) then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedProjectFailed));
  end
  else
  begin
    Report(mProject);
  end;
  FOutput.ShowView;
end;

procedure TAtlasIdeUntestedProject.Report(const AProject: TAtlasUntestedProject);
var
  mUnit: TAtlasUntestedUnit;
  mMethod: TAtlasUntestedMethod;
begin
  for mUnit in AProject.Units do
  begin
    if mUnit.HasTestUnit then
    begin
      FOutput.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.UntestedProjectUnit,
        [mUnit.UnitName, mUnit.Tested, mUnit.Total, Length(mUnit.Untested)]));
    end
    else
    begin
      FOutput.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.UntestedProjectNoTestUnit,
        [mUnit.UnitName, Length(mUnit.Untested)]));
    end;
    for mMethod in mUnit.Untested do
    begin
      FOutput.Jump(mUnit.FileName, mMethod.Name, mMethod.Line, mMethod.Character);
    end;
  end;
  if Length(AProject.Units) = 0 then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedProjectNone));
  end
  else
  begin
    FOutput.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.UntestedProjectSummary,
      [AProject.UntestedCount, Length(AProject.Units)]));
  end;
  if AProject.Skipped > 0 then
  begin
    FOutput.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.UntestedProjectSkipped, [AProject.Skipped]));
  end
  else if AProject.Incomplete then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedProjectIncomplete));
  end;
end;

procedure TAtlasIdeUntestedProject.Run;
var
  mSettings: TAtlasTestingValues;
  mFileName: string;
  mSelf: TAtlasIdeUntestedProject;
  mState: IInterface;
begin
  if FState.Busy then
  begin
    Exit;
  end;
  mFileName := TopUnit;
  if mFileName = '' then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedProjectNoFile));
    FOutput.ShowView;
    Exit;
  end;
  mSettings := TAtlasTestingSettings.Current;
  mSelf := Self;
  mState := FStateRef;
  FState.Busy := Assigned(FScopeOf) and TAtlasTestsHost.RunRequestAsync(FScopeOf(), TAtlasFeature.Build,
    TAtlasTestsServerRequest.Create(TAtlasUntested.cProjectMethod,
    TAtlasUntested.ProjectParams(TLspSessionJson.PathToUri(mFileName), mSettings.TestsCoveredByDepth,
    mSettings.TestsCoveredByPrivate), cTimeoutMs, CancelledFor(mState)),
    procedure(AJson: string)
    begin
      // Der Befehl kann vor der Antwort gehen (Tests ausführen aus): dann nichts mehr anfassen (Regel 3).
      if IsAlive(mState) then
      begin
        mSelf.Answered(AJson);
      end;
    end);
  if FState.Busy then
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedProjectRunning));
  end
  else
  begin
    FOutput.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.UntestedProjectNoServer));
  end;
  FOutput.ShowView;
end;

end.
