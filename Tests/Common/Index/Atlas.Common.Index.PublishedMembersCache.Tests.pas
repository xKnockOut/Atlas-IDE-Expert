/// <summary>Tests des Zwischenspeichers für published-Mitglieder.</summary>
unit Atlas.Common.Index.PublishedMembersCache.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.PublishedMembers,
  Atlas.Common.Index.PublishedMembersCache;

type
  [TestFixture]
  TPublishedMembersCacheTests = class
  private
    FIndex: ISymbolIndex;
    FCache: TPublishedMembersCache;
    /// <summary>Zahl der erzeugenden Läufe von TextOf.</summary>
    FRuns: Integer;
    /// <summary>Text aus dem Speicher; der erzeugende Lauf liest Basis.pas und zählt FRuns.</summary>
    function TextOf(const AIndex: ISymbolIndex; const AReader: TMemberReadText): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MembersHoldWhileTextsStayTheSame;
    [Test]
    procedure IncompleteChainIsNotCached;
    [Test]
    procedure IncompleteDefaultPropertyIsNotCached;
    /// <summary>Gleiche Dateien: ein Lauf; geänderte Datei: neu.</summary>
    [Test]
    procedure TextIsProducedOncePerFileContent;
    /// <summary>Ohne Index gibt es keinen Schlüssel: jeder Aufruf erzeugt neu.</summary>
    [Test]
    procedure WithoutIndexNothingIsKept;
    /// <summary>Zwei Besitzer teilen nichts.</summary>
    [Test]
    procedure CachesAreIndependent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor;

const
  cBasisFile = 'C:\P\Basis.pas';
  cKnopfFile = 'C:\P\Knopf.pas';

  cUnitBasis =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBasis = class(TObject)'#10 +
    '  public'#10 +
    '    property Strings[Index: Integer]: string read GetString write SetString; default;'#10 +
    '  published'#10 +
    '    property Tag: Integer read FTag write FTag default 0;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';

  cUnitKnopf =
    'unit Knopf;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  TKnopf = class(TBasis)'#10 +
    '  published'#10 +
    '    property Enabled: Boolean read FEnabled write FEnabled default True;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';

/// <summary>Leser der Testdateien; Basis.pas mit ASuffix am Ende.</summary>
function Reader(const ASuffix: string): TMemberReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := True;
      if SameText(AFileName, cBasisFile) then
      begin
        AText := cUnitBasis + ASuffix;
      end
      else if SameText(AFileName, cKnopfFile) then
      begin
        AText := cUnitKnopf;
      end
      else
      begin
        AText := '';
        Result := False;
      end;
    end;
end;

/// <summary>Leser ohne Dateien: als hätten sich alle Texte geändert.</summary>
function NothingReader: TMemberReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end;
end;

{ TPublishedMembersCacheTests }

procedure TPublishedMembersCacheTests.Setup;
begin
  FCache := TPublishedMembersCache.Create;
  FRuns := 0;
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, cBasisFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitKnopf, cKnopfFile, nil));
end;

procedure TPublishedMembersCacheTests.TearDown;
begin
  FreeAndNil(FCache);
  FIndex := nil;
end;

function TPublishedMembersCacheTests.TextOf(const AIndex: ISymbolIndex; const AReader: TMemberReadText): string;
begin
  Result := FCache.Text(AIndex, 'messages', AReader,
    function(ARead: TMemberReadText): string
    begin
      Inc(FRuns);
      if not ARead(cBasisFile, Result) then
      begin
        Result := '';
      end;
    end);
end;

procedure TPublishedMembersCacheTests.MembersHoldWhileTextsStayTheSame;
var
  mFirst, mSecond, mThird: TArray<TPublishedMember>;
begin
  mFirst := FCache.Collect(FIndex, 'TKnopf', Reader(''));
  Assert.AreEqual(2, Integer(Length(mFirst)));
  // Gleiche Texte: derselbe Eintrag, also dasselbe Feld.
  mSecond := FCache.Collect(FIndex, 'TKnopf', Reader(''));
  Assert.IsTrue(Pointer(mFirst) = Pointer(mSecond), 'aus dem Speicher');
  // Andere Texte (hier: keine): der Eintrag gilt nicht mehr, neu gelesen bleibt nichts.
  mThird := FCache.Collect(FIndex, 'TKnopf', NothingReader());
  Assert.AreEqual(0, Integer(Length(mThird)));
  mFirst := nil;
  mSecond := nil;
  mThird := nil;
end;

procedure TPublishedMembersCacheTests.IncompleteChainIsNotCached;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnitKnopf, cKnopfFile, nil));
  Assert.AreEqual(1, Integer(Length(FCache.Collect(mIndex, 'TKnopf', Reader('')))));
  // Erst jetzt kommt der Vorfahr in den Index.
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, cBasisFile, nil));
  Assert.AreEqual(2, Integer(Length(FCache.Collect(mIndex, 'TKnopf', Reader('')))), 'geerbte Mitglieder fehlen');
end;

procedure TPublishedMembersCacheTests.IncompleteDefaultPropertyIsNotCached;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnitKnopf, cKnopfFile, nil));
  Assert.AreEqual('', FCache.DefaultProperty(mIndex, 'TKnopf', Reader(''), nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnitBasis, cBasisFile, nil));
  Assert.AreEqual('Strings[Index: Integer]: string', FCache.DefaultProperty(mIndex, 'TKnopf', Reader(''), nil));
end;

procedure TPublishedMembersCacheTests.TextIsProducedOncePerFileContent;
begin
  Assert.AreEqual(cUnitBasis, TextOf(FIndex, Reader('')));
  Assert.AreEqual(cUnitBasis, TextOf(FIndex, Reader('')));
  Assert.AreEqual(1, FRuns, 'zweiter Aufruf aus dem Speicher');
  Assert.AreEqual(cUnitBasis + '//', TextOf(FIndex, Reader('//')));
  Assert.AreEqual(2, FRuns, 'geänderte Datei');
end;

procedure TPublishedMembersCacheTests.WithoutIndexNothingIsKept;
begin
  TextOf(nil, Reader(''));
  TextOf(nil, Reader(''));
  Assert.AreEqual(2, FRuns);
end;

procedure TPublishedMembersCacheTests.CachesAreIndependent;
begin
  TextOf(FIndex, Reader(''));
  FreeAndNil(FCache);
  FCache := TPublishedMembersCache.Create;
  TextOf(FIndex, Reader(''));
  Assert.AreEqual(2, FRuns);
end;

initialization
  TDUnitX.RegisterTestFixture(TPublishedMembersCacheTests);

end.
