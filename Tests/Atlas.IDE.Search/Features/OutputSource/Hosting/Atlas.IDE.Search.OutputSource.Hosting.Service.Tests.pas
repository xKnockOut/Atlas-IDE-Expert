unit Atlas.IDE.Search.OutputSource.Hosting.Service.Tests;

// Ablauf von „Herkunft einer Ausgabe“ (#2613) ohne IDE und Dialog: Anfrage, Liste im Ergebnisfenster und Hinweise.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Results.Contract,
  Atlas.IDE.Search.OutputSource.Hosting.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasOutputServiceTests = class
  private
    FCommand: string;
    FArguments: string;
    FAnswer: string;
    FHint: string;
    FStarts: Boolean;
    FWindow: Boolean;
    FShown: TAtlasResultsItemList;
    FShownCount: Integer;
    FInput: string;
    FPreset: string;
    FAccept: Boolean;
    function Services: TAtlasOutputServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ShowsHitsInResults;
    /// <summary>Befehl lässt sich nicht starten bzw. bleibt ohne Antwort: Hinweis statt Liste.</summary>
    [Test]
    procedure HintsWithoutServer;
    [Test]
    procedure HintsWithoutHits;
    [Test]
    procedure HintsWithoutResultsWindow;
    /// <summary>Abbrechen fragt nichts; der nächste Aufruf zeigt den zuletzt gesuchten Text.</summary>
    [Test]
    procedure CancelAsksNothingAndKeepsLastText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Search.OutputSource.Providers.Answer,
  Atlas.IDE.Search.OutputSource.Hosting.Texts;

const
  cAnswer = '{"units":3,"lines":[{"text":"Fehler 600","matches":[{"pattern":"Fehler %d",' +
    '"file":"C:\\P\\Kunde.pas","line":11,"values":"%d = 600"}]}]}';

type
  /// <summary>Ergebnisfenster zum Schein: reicht die gezeigte Liste weiter.</summary>
  TFakeResults = class(TInterfacedObject, IAtlasResultsItems)
  private
    FOnShow: TProc<TAtlasResultsItemList>;
  public
    constructor Create(const AOnShow: TProc<TAtlasResultsItemList>);
    procedure ShowItems(const AList: TAtlasResultsItemList);
    function RefreshItems(const AList: TAtlasResultsItemList): Boolean;
    procedure ReleaseItems(const AOwner: string);
  end;

{ TFakeResults }

constructor TFakeResults.Create(const AOnShow: TProc<TAtlasResultsItemList>);
begin
  inherited Create;
  FOnShow := AOnShow;
end;

procedure TFakeResults.ShowItems(const AList: TAtlasResultsItemList);
begin
  FOnShow(AList);
end;

function TFakeResults.RefreshItems(const AList: TAtlasResultsItemList): Boolean;
begin
  Result := False;
end;

procedure TFakeResults.ReleaseItems(const AOwner: string);
begin
  // Der Ablauf gibt nichts frei, das macht die Shell beim Stopp.
end;

{ TAtlasOutputServiceTests }

procedure TAtlasOutputServiceTests.Setup;
begin
  FCommand := '';
  FArguments := '';
  FAnswer := cAnswer;
  FHint := '';
  FStarts := True;
  FWindow := True;
  FShown := Default(TAtlasResultsItemList);
  FShownCount := 0;
  FInput := 'Fehler 600';
  FPreset := '';
  FAccept := True;
end;

procedure TAtlasOutputServiceTests.TearDown;
begin
  FCommand := '';
  FArguments := '';
  FAnswer := '';
  FHint := '';
  FShown := Default(TAtlasResultsItemList);
  FInput := 'Fehler 600';
  FPreset := '';
  FAccept := True;
end;

function TAtlasOutputServiceTests.Services: TAtlasOutputServices;
begin
  Result := Default(TAtlasOutputServices);
  Result.Answers := TAtlasOutputAnswers.Create;
  Result.Command :=
    function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal; const ADone: TProc<string>): Boolean
    begin
      FCommand := ACommand;
      FArguments := AArgumentsJson;
      Result := FStarts;
      if Result then
      begin
        ADone(FAnswer);
      end;
    end;
  Result.Hint :=
    procedure(AText: string)
    begin
      FHint := AText;
    end;
  Result.Results :=
    function: IAtlasResultsItems
    begin
      Result := nil;
      if FWindow then
      begin
        Result := TFakeResults.Create(
          procedure(AList: TAtlasResultsItemList)
          begin
            FShown := AList;
            Inc(FShownCount);
          end);
      end;
    end;
  Result.Input :=
    function(var AText: string): Boolean
    begin
      FPreset := AText;
      Result := FAccept;
      if Result then
      begin
        AText := FInput;
      end;
    end;
end;

procedure TAtlasOutputServiceTests.ShowsHitsInResults;
begin
  TAtlasOutputSearch.Run(Services);
  Assert.AreEqual('atlas.server.findOutputSource', FCommand);
  Assert.Contains(FArguments, 'Fehler 600');
  Assert.AreEqual('', FHint);
  Assert.AreEqual(1, FShownCount);
  Assert.AreEqual(TAtlasOutputStrings.Fmt(TAtlasOutputTextId.ListTitle, [1, 1]), FShown.Title);
end;

procedure TAtlasOutputServiceTests.HintsWithoutServer;
begin
  FStarts := False;
  TAtlasOutputSearch.Run(Services);
  Assert.AreEqual(TAtlasOutputStrings.Text(TAtlasOutputTextId.NoServer), FHint, 'nicht gestartet');
  FHint := '';
  FStarts := True;
  FAnswer := '';
  TAtlasOutputSearch.Run(Services);
  Assert.AreEqual(TAtlasOutputStrings.Text(TAtlasOutputTextId.NoServer), FHint, 'ohne Antwort');
  Assert.AreEqual(0, FShownCount);
end;

procedure TAtlasOutputServiceTests.HintsWithoutHits;
begin
  FAnswer := '{"units":3,"lines":[]}';
  TAtlasOutputSearch.Run(Services);
  Assert.AreEqual(TAtlasOutputStrings.Fmt(TAtlasOutputTextId.NoHits, [3]), FHint);
  Assert.AreEqual(0, FShownCount);
end;

procedure TAtlasOutputServiceTests.HintsWithoutResultsWindow;
begin
  FWindow := False;
  TAtlasOutputSearch.Run(Services);
  Assert.AreEqual(TAtlasOutputStrings.Text(TAtlasOutputTextId.NoResults), FHint);
end;

procedure TAtlasOutputServiceTests.CancelAsksNothingAndKeepsLastText;
begin
  TAtlasOutputSearch.Run(Services);
  FCommand := '';
  FAccept := False;
  TAtlasOutputSearch.Run(Services);
  Assert.AreEqual('', FCommand);
  Assert.AreEqual(FInput, FPreset);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOutputServiceTests);

end.
