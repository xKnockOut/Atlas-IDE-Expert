unit Atlas.IDE.Build.ProjectOptionSearch.Adapters.Palette.Tests;

// Optionssuche in der Befehlspalette (#792): Präfix „option:“ ohne Rücksicht auf Groß- und Kleinschreibung, Beispiel
// bei leerer Eingabe, Treffer als Zeilen mit Seite, Wert und Schalter, begrenzte Zahl der Zeilen, Fehlerzeile ohne
// Server, Öffnen und Kopieren des gewählten Treffers, nach dem Schließen keine Anzeige mehr.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Commands.Contract,
  Atlas.IDE.Build.ProjectOptionSearch.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasOptionSearchPaletteTests = class
  private
    FGroup: TAtlasPaletteGroup;
    FShown: Integer;
    FAsked: TArray<string>;
    FAnswer: TProc<TAtlasOptionSearchResult>;
    FReachable: Boolean;
    FOpened: string;
    FCopied: string;
    FCopiedColumns: Integer;
    function NewSource: IAtlasPaletteSource;
    function SampleResult(AHits: Integer): TAtlasOptionSearchResult;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PrefixIsOptionColonIgnoringCase;
    [Test]
    procedure EmptyInputShowsExample;
    [Test]
    procedure TypingAsksServerAndShowsWaiting;
    [Test]
    procedure AnswerBecomesRows;
    [Test]
    procedure RowsAreLimited;
    [Test]
    procedure NoHitsSaysSo;
    [Test]
    procedure UnreachableServerShowsError;
    [Test]
    procedure EnterOpensPageOfHit;
    [Test]
    procedure CtrlCCopiesNameAndValues;
    [Test]
    procedure UnknownItemDoesNothing;
    [Test]
    procedure AnswerAfterCloseShowsNothing;
  end;

implementation

uses
  Atlas.IDE.Build.ProjectOptionSearch.Adapters.Palette;

{ TAtlasOptionSearchPaletteTests }

procedure TAtlasOptionSearchPaletteTests.Setup;
begin
  FGroup := TAtlasPaletteGroup.None;
  FShown := 0;
  FAsked := nil;
  FAnswer := nil;
  FReachable := True;
  FOpened := '';
  FCopied := '';
  FCopiedColumns := 0;
end;

procedure TAtlasOptionSearchPaletteTests.TearDown;
begin
  FGroup := TAtlasPaletteGroup.None;
  FAsked := nil;
  FAnswer := nil;
  FOpened := '';
  FCopied := '';
end;

function TAtlasOptionSearchPaletteTests.NewSource: IAtlasPaletteSource;
var
  mTexts: TAtlasOptionSearchPaletteTexts;
  mSelf: TAtlasOptionSearchPaletteTests;
begin
  mSelf := Self;
  mTexts := Default(TAtlasOptionSearchPaletteTexts);
  mTexts.Title := 'Projektoptionen';
  mTexts.Status := 'Enter: Seite öffnen';
  mTexts.Empty := 'Beispiel';
  mTexts.NoHits := 'Nichts';
  mTexts.Searching := 'Suche …';
  mTexts.NoServer := 'Kein Server';
  mTexts.Value :=
    function(const AHit: TAtlasOptionSearchHit): string
    begin
      Result := 'Wert ' + AHit.Name;
    end;
  Result := TAtlasOptionSearchPaletteSource.Create(mTexts,
    function(const AQuery: string; const ADone: TProc<TAtlasOptionSearchResult>): Boolean
    begin
      mSelf.FAsked := mSelf.FAsked + [AQuery];
      mSelf.FAnswer := ADone;
      Result := mSelf.FReachable;
    end,
    procedure(const AHit: TAtlasOptionSearchHit)
    begin
      mSelf.FOpened := AHit.Name;
    end,
    procedure(const AHit: TAtlasOptionSearchHit; const AColumns: TArray<string>)
    begin
      mSelf.FCopied := AHit.Name;
      mSelf.FCopiedColumns := Length(AColumns);
    end);
  Result.Opened(
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      mSelf.FGroup := AGroup;
      Inc(mSelf.FShown);
    end);
end;

function TAtlasOptionSearchPaletteTests.SampleResult(AHits: Integer): TAtlasOptionSearchResult;
var
  mIndex: Integer;
  mHit: TAtlasOptionSearchHit;
begin
  Result := Default(TAtlasOptionSearchResult);
  Result.Columns := TArray<string>.Create('Debug, Win32', 'Release, Win32');
  Result.Total := AHits;
  for mIndex := 1 to AHits do
  begin
    mHit := Default(TAtlasOptionSearchHit);
    mHit.Name := 'DCC_Option' + IntToStr(mIndex);
    mHit.Display := 'Option ' + IntToStr(mIndex);
    mHit.Page := 'Erstellen › Delphi-Compiler › Kompilieren';
    mHit.Switch := '$R';
    mHit.Known := True;
    Result.Hits := Result.Hits + [mHit];
  end;
end;

procedure TAtlasOptionSearchPaletteTests.PrefixIsOptionColonIgnoringCase;
var
  mQuery: string;
begin
  Assert.AreEqual('option:', (NewSource as IAtlasPalettePrefix).Prefix);
  Assert.IsTrue(TAtlasOptionSearchPaletteSource.QueryOf('option: range', mQuery));
  Assert.AreEqual('range', mQuery);
  Assert.IsTrue(TAtlasOptionSearchPaletteSource.QueryOf('Option:$R ', mQuery), 'Großschreibung, kein Leerzeichen');
  Assert.AreEqual('$R', mQuery);
  Assert.IsTrue(TAtlasOptionSearchPaletteSource.QueryOf('OPTION:', mQuery));
  Assert.AreEqual('', mQuery);
  Assert.IsFalse(TAtlasOptionSearchPaletteSource.QueryOf('range', mQuery), 'ohne Präfix');
end;

procedure TAtlasOptionSearchPaletteTests.EmptyInputShowsExample;
var
  mSource: IAtlasPaletteSource;
begin
  mSource := NewSource;
  mSource.Changed('option:');
  Assert.AreEqual('Projektoptionen', FGroup.Title);
  Assert.AreEqual('Beispiel', FGroup.Status);
  Assert.AreEqual(0, Integer(Length(FGroup.Items)));
  Assert.AreEqual(0, Integer(Length(FAsked)), 'ohne Eingabe keine Anfrage');
end;

procedure TAtlasOptionSearchPaletteTests.TypingAsksServerAndShowsWaiting;
var
  mSource: IAtlasPaletteSource;
begin
  mSource := NewSource;
  mSource.Changed('option: range');
  Assert.AreEqual(1, Integer(Length(FAsked)));
  Assert.AreEqual('range', FAsked[0]);
  Assert.AreEqual('Suche …', FGroup.Status);
end;

procedure TAtlasOptionSearchPaletteTests.AnswerBecomesRows;
var
  mSource: IAtlasPaletteSource;
begin
  mSource := NewSource;
  mSource.Changed('option: range');
  FAnswer(SampleResult(2));
  Assert.AreEqual('Enter: Seite öffnen', FGroup.Status);
  Assert.AreEqual('range', FGroup.Highlight, 'die Eingabe wird in den Zeilen hervorgehoben');
  Assert.AreEqual(2, Integer(Length(FGroup.Items)));
  Assert.AreEqual(TAtlasOptionSearchPaletteSource.cItemPrefix + 'DCC_Option1', FGroup.Items[0].Id);
  Assert.AreEqual('Option 1', FGroup.Items[0].Caption);
  Assert.AreEqual('Erstellen › Delphi-Compiler › Kompilieren', FGroup.Items[0].Path);
  Assert.AreEqual('Wert DCC_Option1', FGroup.Items[0].Description);
  Assert.AreEqual('$R', FGroup.Items[0].Badge);
  Assert.IsTrue(FGroup.Items[0].IsAtlas);
end;

procedure TAtlasOptionSearchPaletteTests.RowsAreLimited;
var
  mSource: IAtlasPaletteSource;
begin
  mSource := NewSource;
  mSource.Changed('option: a');
  FAnswer(SampleResult(TAtlasOptionSearchPaletteSource.cMaxItems + 5));
  Assert.AreEqual(TAtlasOptionSearchPaletteSource.cMaxItems, Integer(Length(FGroup.Items)));
end;

procedure TAtlasOptionSearchPaletteTests.NoHitsSaysSo;
var
  mSource: IAtlasPaletteSource;
begin
  mSource := NewSource;
  mSource.Changed('option: zzz');
  FAnswer(SampleResult(0));
  Assert.AreEqual('Nichts', FGroup.Status);
  Assert.AreEqual(0, Integer(Length(FGroup.Items)));
end;

procedure TAtlasOptionSearchPaletteTests.UnreachableServerShowsError;
var
  mSource: IAtlasPaletteSource;
begin
  FReachable := False;
  mSource := NewSource;
  mSource.Changed('option: range');
  Assert.AreEqual('Kein Server', FGroup.Status);
  Assert.AreEqual(0, Integer(Length(FGroup.Items)));
end;

procedure TAtlasOptionSearchPaletteTests.EnterOpensPageOfHit;
var
  mSource: IAtlasPaletteSource;
begin
  mSource := NewSource;
  mSource.Changed('option: range');
  FAnswer(SampleResult(3));
  mSource.Execute(FGroup.Items[1], TAtlasPaletteAction.Open);
  Assert.AreEqual('DCC_Option2', FOpened);
  Assert.AreEqual('', FCopied);
end;

procedure TAtlasOptionSearchPaletteTests.CtrlCCopiesNameAndValues;
var
  mSource: IAtlasPaletteSource;
begin
  mSource := NewSource;
  mSource.Changed('option: range');
  FAnswer(SampleResult(3));
  mSource.Execute(FGroup.Items[2], TAtlasPaletteAction.Copy);
  Assert.AreEqual('DCC_Option3', FCopied);
  Assert.AreEqual(2, FCopiedColumns, 'die Überschriften der Spalten gehen mit');
  Assert.AreEqual('', FOpened);
end;

procedure TAtlasOptionSearchPaletteTests.UnknownItemDoesNothing;
var
  mSource: IAtlasPaletteSource;
  mItem: TAtlasCommand;
begin
  mSource := NewSource;
  mSource.Changed('option: range');
  FAnswer(SampleResult(1));
  mItem := Default(TAtlasCommand);
  mItem.Id := 'Atlas.Other';
  mSource.Execute(mItem, TAtlasPaletteAction.Open);
  Assert.AreEqual('', FOpened);
end;

procedure TAtlasOptionSearchPaletteTests.AnswerAfterCloseShowsNothing;
var
  mSource: IAtlasPaletteSource;
  mBefore: Integer;
begin
  mSource := NewSource;
  mSource.Changed('option: range');
  mBefore := FShown;
  mSource.Closed;
  FAnswer(SampleResult(2));
  Assert.AreEqual(mBefore, FShown, 'Antworten nach dem Schließen erreichen die Palette nicht');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOptionSearchPaletteTests);

end.
