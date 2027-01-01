/// <summary>Adapter zwischen Mcp und dem Host: get_affected_tests bestimmt die betroffenen Tests wie
/// --affected-tests.</summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: get_affected_tests (#1353) fragt den Bericht über IMcpAffectedTests, der
/// Host bestimmt die betroffenen Tests wie --affected-tests (TCoreAffectedTests) aus dem Unterschied laut Git oder SVN,
/// dem Index des Arbeitsbereichs und den Optionen der Auswirkungsanalyse; mit units (#4053) die Testunits, die diese
/// Units einbinden, über den Uses-Graphen der Gruppe. Erzeugt nur in Shell.* und in Tests; kennt nur die
/// Mcp-Contracts und den Host.</remarks>
unit Adapters.Mcp.AffectedTests;

interface

uses
  System.SysUtils,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Semantics.References,
  Atlas.Common.Testing.AffectedTests.Types,
  Mcp.Contract.AffectedTests,
  Mcp.Contract.Workspace,
  Core.VersionControlChanges;

type
  TMcpAffectedTestsAdapter = class(TInterfacedObject, IMcpAffectedTests)
  private
    FWorkspace: IMcpWorkspace;
    FAccess: TFunc<TCoreVcsAccess>;
    FImpactOptions: TImpactOptionsProvider;
    FUsesGraph: TUsesGraphService;
    /// <summary>Betroffene Tests zu AQuery und ARequest in AFound; False mit AError, wenn die Versionsverwaltung
    /// scheitert.</summary>
    function Changed(const AQuery: TMcpAffectedQuery; const ARequest: TAffectedRequest; out AFound: TAffectedResult;
      out AError: string): Boolean;
  public
    /// <summary>AAccess liefert für jede Anfrage einen neuen Zugang zur Versionsverwaltung; AImpactOptions Tiefe,
    /// Treffersicherheit und Zeitlimit wie get_impact; AUsesGraph der Gruppe für units (gehört dem Aufrufer).
    /// </summary>
    constructor Create(const AWorkspace: IMcpWorkspace; const AAccess: TFunc<TCoreVcsAccess>;
      const AImpactOptions: TImpactOptionsProvider; AUsesGraph: TUsesGraphService);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AWorkspace: IMcpWorkspace; const AAccess: TFunc<TCoreVcsAccess>;
      const AImpactOptions: TImpactOptionsProvider; AUsesGraph: TUsesGraphService): IMcpAffectedTests; static;
    /// <summary>Anfrage ohne Änderung: Dateien und Testprogramme von AWorkspace, Treffersicherheit und Zeitlimit wie
    /// get_impact, Testunits aus allen Testprogrammen.</summary>
    class function RequestOf(const AWorkspace: IMcpWorkspace; const AImpactOptions: TImpactOptionsProvider;
      const AReadText: TReferenceReadText): TAffectedRequest; static;
    /// <inheritdoc/>
    function Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
  end;

implementation

uses
  Adapters.Mcp.Workspace,
  Atlas.Common.Testing.AffectedTests.Report,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Localization.RequestTexts,
  Core.AffectedTests,
  Atlas.Common.Testing.Settings,
  Atlas.Common.Testing.TestUnits.Settings;

type
{$SCOPEDENUMS ON}
  TMcpAffectedText = (AllNeeded, NoneAffected);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpAffectedText] of TAtlasText = (
    (De: 'Alle Tests nötig: %s'; En: 'All tests needed: %s'),
    (De: 'Keine betroffenen Tests gegenüber %s.'; En: 'No affected tests compared with %s.'));

/// <summary>Format dunitx: nur das --run-Argument; ohne Argument sagt der Text warum.</summary>
function DUnitXText(const AFound: TAffectedResult): string;
begin
  if AFound.All then
  begin
    Result := cTexts[TMcpAffectedText.AllNeeded].Fmt([AFound.AllReason]);
  end
  else if (Length(AFound.Tests) = 0) and (AFound.Units <> nil) then
  begin
    Result := TrimRight(TAffectedReport.ToText(AFound));
  end
  else if Length(AFound.Tests) = 0 then
  begin
    Result := cTexts[TMcpAffectedText.NoneAffected].Fmt([AFound.Base]);
  end
  else if not TAffectedReport.DUnitXArgument(AFound, Result) then
  begin
    Result := cTexts[TMcpAffectedText.AllNeeded].Fmt([TCoreAffectedTests.TooManyForRun]);
  end;
end;

function CoreQueryOf(const AQuery: TMcpAffectedQuery): TCoreAffectedQuery;
begin
  Result := Default(TCoreAffectedQuery);
  Result.WorkingDir := AQuery.Root;
  Result.Base := AQuery.Base;
  Result.IncludeUncommitted := AQuery.IncludeUncommitted;
  Result.Depth := AQuery.Depth;
end;

{ TMcpAffectedTestsAdapter }

constructor TMcpAffectedTestsAdapter.Create(const AWorkspace: IMcpWorkspace; const AAccess: TFunc<TCoreVcsAccess>;
  const AImpactOptions: TImpactOptionsProvider; AUsesGraph: TUsesGraphService);
begin
  inherited Create;
  FWorkspace := AWorkspace;
  FAccess := AAccess;
  FImpactOptions := AImpactOptions;
  FUsesGraph := AUsesGraph;
end;

class function TMcpAffectedTestsAdapter.New(const AWorkspace: IMcpWorkspace; const AAccess: TFunc<TCoreVcsAccess>;
  const AImpactOptions: TImpactOptionsProvider; AUsesGraph: TUsesGraphService): IMcpAffectedTests;
begin
  Result := TMcpAffectedTestsAdapter.Create(AWorkspace, AAccess, AImpactOptions, AUsesGraph);
end;

class function TMcpAffectedTestsAdapter.RequestOf(const AWorkspace: IMcpWorkspace;
  const AImpactOptions: TImpactOptionsProvider; const AReadText: TReferenceReadText): TAffectedRequest;
begin
  Result := Default(TAffectedRequest);
  Result.Files := AWorkspace.AllFiles;
  Result.TestPrograms := TCoreAffectedTests.TestPrograms(Result.Files, AReadText);
  Result.Options := AImpactOptions('');
  Result.Options.Tests :=
    TCoreAffectedTests.TestScope(TTestUnitSettings.From(AWorkspace.Settings).Pattern, Result.TestPrograms,
    AReadText);
end;

function TMcpAffectedTestsAdapter.Changed(const AQuery: TMcpAffectedQuery; const ARequest: TAffectedRequest;
  out AFound: TAffectedResult; out AError: string): Boolean;
var
  mResolver: TNameResolver;
  mAccess: TCoreVcsAccess;
begin
  Result := True;
  // Über eine Variable halten: als const-Argument würde der Probelauf nie freigegeben.
  mAccess := FAccess();
  mResolver := TNameResolver.Create(FWorkspace.Index, FWorkspace.UnitLoader());
  try
    mResolver.Namespaces := FWorkspace.Namespaces;
    try
      AFound := TCoreAffectedTests.Run(mAccess, FWorkspace.Settings, CoreQueryOf(AQuery),
        TCoreAffectedSources.New(mResolver, FWorkspace.Index, TCoreAffectedTests.FileReader(FWorkspace.Encodings),
        TMcpWorkspaceAdapter.SourceOf(FWorkspace)), ARequest, nil);
    except
      on E: EVcsChanges do
      begin
        AError := E.Message;
        Result := False;
      end;
    end;
  finally
    mResolver.Free;
  end;
end;

function TMcpAffectedTestsAdapter.Report(const AQuery: TMcpAffectedQuery; out AText, AError: string): Boolean;
var
  mFormat: TAffectedFormat;
  mRequest: TAffectedRequest;
  mFound: TAffectedResult;
begin
  AText := '';
  AError := '';
  if not TTestsSettings.From(FWorkspace.Settings).Affected then
  begin
    AError := TCoreAffectedTests.OffMessage;
    Exit(False);
  end;
  if not TAffectedReport.TryParseFormat(AQuery.Format, mFormat) then
  begin
    AError := TRequestTexts.Choice('format', ['text', 'json', 'dunitx', 'fpclist']);
    Exit(False);
  end;
  mRequest := RequestOf(FWorkspace, FImpactOptions, TCoreAffectedTests.FileReader(FWorkspace.Encodings));
  if (AQuery.Units <> nil) and (FUsesGraph = nil) then
  begin
    AError := TRequestTexts.NoProject;
    Result := False;
  end
  else if AQuery.Units <> nil then
  begin
    Result := TCoreAffectedTests.ForUnits(FUsesGraph, AQuery.Units, AQuery.Depth, AQuery.Root,
      mRequest.Options.Tests, mFound, AError);
  end
  else
  begin
    Result := Changed(AQuery, mRequest, mFound, AError);
  end;
  if not Result then
  begin
    Exit;
  end;
  case mFormat of
    TAffectedFormat.DUnitX:
      AText := DUnitXText(mFound);
    TAffectedFormat.FpcList:
      AText := TAffectedReport.FpcList(mFound, TAffectedFpcLists.Load(AQuery.Root));
  else
    AText := TAffectedReport.Render(mFound, mFormat);
  end;
end;

initialization
  TAtlasTextTables.Add('Adapters.Mcp.AffectedTests', cTexts);

end.
