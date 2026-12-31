unit Atlas.IDE.Search.Meaning.Hosting.Service.Tests;

// Ablauf der Suche nach Bedeutung (#2294) ohne IDE: Anfrage, Liste im Ergebnisfenster und Hinweise.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Results.Contract,
  Atlas.IDE.Search.Meaning.Hosting.Service;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasMeaningServiceTests = class
  private
    FCommand: string;
    FArguments: string;
    FAnswer: string;
    FHint: string;
    FStarts: Boolean;
    FWindow: Boolean;
    FShown: TAtlasResultsItemList;
    FShownCount: Integer;
    function Services: TAtlasMeaningServices;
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
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Search.Meaning.Providers.Answer,
  Atlas.IDE.Search.Meaning.Hosting.Texts;

const
  cAnswer = '{"words":1,"units":3,"hits":[{"name":"TKunde.Rabatt","kind":"routine",' +
    '"unit":"Kunde","file":"C:\\P\\Kunde.pas","line":11,"reason":"Name"}]}';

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

{ TAtlasMeaningServiceTests }

procedure TAtlasMeaningServiceTests.Setup;
begin
  FCommand := '';
  FArguments := '';
  FAnswer := cAnswer;
  FHint := '';
  FStarts := True;
  FWindow := True;
  FShown := Default(TAtlasResultsItemList);
  FShownCount := 0;
end;

procedure TAtlasMeaningServiceTests.TearDown;
begin
  FCommand := '';
  FArguments := '';
  FAnswer := '';
  FHint := '';
  FShown := Default(TAtlasResultsItemList);
end;

function TAtlasMeaningServiceTests.Services: TAtlasMeaningServices;
begin
  Result := Default(TAtlasMeaningServices);
  Result.Answers := TAtlasMeaningAnswers.Create;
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
  Result.EditorUri :=
    function: string
    begin
      Result := 'file:///C:/P/Kunde.pas';
    end;
end;

procedure TAtlasMeaningServiceTests.ShowsHitsInResults;
begin
  TAtlasMeaningSearch.Ask(Services, 'Rabatt');
  Assert.AreEqual('atlas.server.searchMeaning', FCommand);
  Assert.Contains(FArguments, 'file:///C:/P/Kunde.pas');
  Assert.AreEqual('', FHint);
  Assert.AreEqual(1, FShownCount);
  Assert.AreEqual(TAtlasMeaningStrings.Fmt(TAtlasMeaningTextId.ListTitle, ['Rabatt', 1]), FShown.Title);
end;

procedure TAtlasMeaningServiceTests.HintsWithoutServer;
begin
  FStarts := False;
  TAtlasMeaningSearch.Ask(Services, 'Rabatt');
  Assert.AreEqual(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoServer), FHint, 'nicht gestartet');
  FHint := '';
  FStarts := True;
  FAnswer := '';
  TAtlasMeaningSearch.Ask(Services, 'Rabatt');
  Assert.AreEqual(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoServer), FHint, 'ohne Antwort');
  Assert.AreEqual(0, FShownCount);
end;

procedure TAtlasMeaningServiceTests.HintsWithoutHits;
begin
  FAnswer := '{"words":0,"units":3,"hits":[]}';
  TAtlasMeaningSearch.Ask(Services, 'der die das');
  Assert.AreEqual(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoWords), FHint, 'nur Füllwörter');
  FAnswer := '{"words":1,"units":3,"hits":[]}';
  TAtlasMeaningSearch.Ask(Services, 'Rabatt');
  Assert.AreEqual(TAtlasMeaningStrings.Fmt(TAtlasMeaningTextId.NoHits, ['Rabatt']), FHint);
  Assert.AreEqual(0, FShownCount);
end;

procedure TAtlasMeaningServiceTests.HintsWithoutResultsWindow;
begin
  FWindow := False;
  TAtlasMeaningSearch.Ask(Services, 'Rabatt');
  Assert.AreEqual(TAtlasMeaningStrings.Text(TAtlasMeaningTextId.NoResults), FHint);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMeaningServiceTests);

end.
