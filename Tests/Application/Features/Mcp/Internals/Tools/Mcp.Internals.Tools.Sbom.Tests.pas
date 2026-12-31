unit Mcp.Internals.Tools.Sbom.Tests;

// Tests für get_sbom am Server: Die Argumente kommen vollständig beim Adapter an, sein Fehler wird Werkzeugfehler.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Tests.McpToolBench;

type
  [TestFixture]
  TMcpToolsSbomTests = class
  private
    FBench: TMcpToolBench;
    /// <summary>Meldet get_sbom mit einem Adapter an, der die Anfrage als Text liefert oder mit AError scheitert.
    /// </summary>
    procedure Prepare(const AError: string);
    /// <summary>Beschreibung des Werkzeugs, angemeldet in der Sprache ALanguage.</summary>
    function DescriptionIn(ALanguage: TTextLanguage): string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ArgumentsReachAdapter;
    [Test]
    procedure WithoutArgumentsWritesFile;
    [Test]
    procedure FailureIsToolError;
    /// <summary>Die Beschreibung für den Client sagt, wann das Werkzeug ins Netz geht und Schwachstellen nennt.
    /// </summary>
    [Test]
    procedure DescriptionNamesTheOsvQuery;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Mcp.Contract.Sbom,
  Mcp.Internals.Tools.Context,
  Mcp.Internals.Tools.Sbom;

type
  /// <summary>Stückliste, die nur die Anfrage wiedergibt.</summary>
  TEchoSbom = class(TInterfacedObject, IMcpSbom)
  private
    FError: string;
  public
    constructor Create(const AError: string);
    function Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
  end;

constructor TEchoSbom.Create(const AError: string);
begin
  inherited Create;
  FError := AError;
end;

function TEchoSbom.Build(const AQuery: TMcpSbomQuery; out AText, AError: string): Boolean;
begin
  AError := FError;
  AText := string.Join('|', TArray<string>.Create(AQuery.Root, AQuery.Project, AQuery.Config, AQuery.Platform,
    AQuery.Format, AQuery.Output, AQuery.Map, BoolToStr(AQuery.DryRun, True)));
  Result := AError = '';
end;

{ TMcpToolsSbomTests }

procedure TMcpToolsSbomTests.Prepare(const AError: string);
var
  mContext: TMcpToolContext;
begin
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  mContext := FBench.NewContext;
  mContext.Adapters.Sbom := TEchoSbom.Create(AError);
  RegisterSbomTool(mContext);
end;

procedure TMcpToolsSbomTests.TearDown;
begin
  FreeAndNil(FBench);
end;

procedure TMcpToolsSbomTests.ArgumentsReachAdapter;
begin
  Prepare('');
  Assert.AreEqual('C:\P|App.dproj|Debug|Win64|spdx|aus.json|App.map|True', FBench.Text('get_sbom',
    '{"project":"App.dproj","config":"Debug","platform":"Win64","format":"spdx","output":"aus.json",' +
    '"map":"App.map","dryRun":true}'));
end;

procedure TMcpToolsSbomTests.WithoutArgumentsWritesFile;
begin
  Prepare('');
  Assert.AreEqual('C:\P|||||||False', FBench.Text('get_sbom', '{}'));
end;

procedure TMcpToolsSbomTests.FailureIsToolError;
begin
  Prepare('Projekt fehlt');
  Assert.AreEqual('Projekt fehlt', FBench.Error('get_sbom', '{}'));
end;

function TMcpToolsSbomTests.DescriptionIn(ALanguage: TTextLanguage): string;
var
  mSaved: TTextLanguage;
  mListed: TJSONObject;
begin
  mSaved := TAtlasLocale.Language;
  TAtlasLocale.Use(ALanguage);
  try
    FreeAndNil(FBench);
    Prepare('');
    mListed := FBench.Server.ListTools;
    try
      Result := mListed.GetValue<TJSONArray>('tools').Items[0].GetValue<string>('description');
    finally
      mListed.Free;
    end;
  finally
    TAtlasLocale.Use(mSaved);
  end;
end;

procedure TMcpToolsSbomTests.DescriptionNamesTheOsvQuery;
var
  mLanguage: TTextLanguage;
  mDescription: string;
begin
  for mLanguage := Low(TTextLanguage) to High(TTextLanguage) do
  begin
    mDescription := DescriptionIn(mLanguage);
    Assert.IsTrue(mDescription.Contains('sbom.vulnerabilities'), 'Einstellung in ' + TAtlasLocale.Code(mLanguage));
    Assert.IsTrue(mDescription.Contains('OSV.dev'), 'Netzzugriff in ' + TAtlasLocale.Code(mLanguage));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpToolsSbomTests);

end.
