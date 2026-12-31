/// <summary>Befehl „Test für überlebende Mutante vorschlagen …“ über den Ablauf der Grenzfälle.</summary>
/// <remarks>
/// Befehl „Test für überlebende Mutante vorschlagen …“ (#2406, tests.mutation.suggest):
/// - Mutante: die erste überlebende (sonst die erste ohne Abdeckung) in der zuletzt rechts geklickten Zeile der Rinne
///   bzw. an der Schreibmarke, aus den Ergebnissen des Mutationslaufs (TAtlasIdeMutationRun.Current).
/// - Vorschlag, Vorschau und Anlegen: der Ablauf der Grenzfälle (TAtlasIdeBoundaryCases.OpenForMutant) mit
///   atlas.server.mutantCases statt der Grenzfälle; das Anlegen ist ein Rückgängig-Schritt im Editor.
/// - Danach speichert Atlas die Testunit (der Mutationslauf baut aus den Dateien auf der Platte) und prüft die
///   Routine der Mutante erneut (TAtlasIdeMutationRun.StartAt); mit tests.mutation.tests = reaching läuft nur, was die
///   Routine erreicht, der neue Test gehört dazu. Ist ein Lauf aktiv oder lässt sich die Unit nicht speichern, sagt
///   die Meldungsansicht, wie man die Prüfung selbst startet.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.MutantSuggestCommand;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Tests.Testing.Internals.MutationResults,
  Atlas.IDE.Tests.Testing.Internals.BoundaryCasesCommand;

type
  TAtlasIdeMutantSuggest = class
  private
    FBoundary: TAtlasIdeBoundaryCases;
    /// <summary>Die Mutante der gewählten Zeile des oberen Editors; False ohne Lauf, Unit oder überlebende Mutante.
    /// </summary>
    class function Chosen(out AFileName: string; out ALine: Integer; out AOutcome: TAtlasMutationOutcome): Boolean;
      static;
    /// <summary>Nach dem Anlegen: Testunit ATestFile speichern und die Mutante an ALine in AFileName neu
    /// prüfen.</summary>
    procedure Recheck(const AFileName: string; ALine: Integer; const ATestFile: string);
  public
    /// <summary>ABoundary gehört dem Aufrufer und lebt länger.</summary>
    constructor Create(ABoundary: TAtlasIdeBoundaryCases);
    /// <summary>Befehl sichtbar: tests.run, tests.mutation und tests.mutation.suggest an.</summary>
    class function Wanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Befehl „Test für überlebende Mutante vorschlagen …“.</summary>
    procedure Run;
  end;

implementation

uses
  System.Math,
  Atlas.Text.Lines,
  Atlas.Plugin.Lsp.Uris,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.IDE.Tests.Testing.Internals.GutterTarget,
  Atlas.IDE.Tests.Testing.Internals.MutationPlan,
  Atlas.IDE.Tests.Testing.Internals.MutationRun,
  Atlas.IDE.Tests.Testing.Internals.Output,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggest,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggestTexts,
  Atlas.IDE.Tests.Testing.Internals.Settings;

{ TAtlasIdeMutantSuggest }

constructor TAtlasIdeMutantSuggest.Create(ABoundary: TAtlasIdeBoundaryCases);
begin
  inherited Create;
  FBoundary := ABoundary;
end;

class function TAtlasIdeMutantSuggest.Wanted(const ASettings: TAtlasPluginSettings): Boolean;
var
  mTesting: TAtlasTestingValues;
begin
  mTesting := TAtlasTestingSettings.From(ASettings);
  Result := ASettings.TestRun and mTesting.TestsMutation and mTesting.TestsMutationSuggest;
end;

class function TAtlasIdeMutantSuggest.Chosen(out AFileName: string; out ALine: Integer;
  out AOutcome: TAtlasMutationOutcome): Boolean;
begin
  AFileName := '';
  ALine := -1;
  AOutcome := Default(TAtlasMutationOutcome);
  Result := (TAtlasIdeMutationRun.Current <> nil) and TAtlasGutterTarget.TopUnit(AFileName, ALine) and
    TAtlasMutantSuggest.Pick(TAtlasIdeMutationRun.Current.MarksOf(AFileName,
    TTextLines.SplitLines(TAtlasTestsHost.CurrentText(AFileName))), ALine, AOutcome);
end;

procedure TAtlasIdeMutantSuggest.Run;
var
  mFileName: string;
  mLine: Integer;
  mOutcome: TAtlasMutationOutcome;
  mSelf: TAtlasIdeMutantSuggest;
  mRecheck: TProc<string>;
begin
  if not Chosen(mFileName, mLine, mOutcome) then
  begin
    TAtlasIdeTestsOutput.Say(TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.NoMutant,
      [Max(mLine + 1, 1)]));
    Exit;
  end;
  mSelf := Self;
  mRecheck :=
    procedure(ATestFile: string)
    begin
      mSelf.Recheck(mFileName, mLine, ATestFile);
    end;
  FBoundary.OpenForMutant(mFileName, mLine, TAtlasMutantSuggest.RequestJson(TLspUris.FromPath(mFileName), mOutcome,
    mLine), mRecheck);
end;

procedure TAtlasIdeMutantSuggest.Recheck(const AFileName: string; ALine: Integer; const ATestFile: string);
var
  mTest: string;
begin
  mTest := ExtractFileName(ATestFile);
  if not TAtlasIdeFiles.SaveFile(ATestFile) then
  begin
    TAtlasIdeTestsOutput.Say(TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.NotSaved, [mTest]));
  end
  else if (TAtlasIdeMutationRun.Current = nil) or TAtlasIdeMutationRun.Current.Running then
  begin
    TAtlasIdeTestsOutput.Say(TAtlasMutantSuggestStrings.Text(TAtlasMutantSuggestTextId.RecheckBusy));
  end
  else
  begin
    TAtlasIdeTestsOutput.Say(TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.Rechecking, [mTest,
      ALine + 1]));
    TAtlasIdeMutationRun.Current.StartAt(TAtlasMutationScope.Routine, AFileName, ALine);
  end;
end;

end.
