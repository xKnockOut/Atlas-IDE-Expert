unit Mcp.Internals.IndexTools.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpIndexToolsTests = class
  public
    [Test]
    procedure FindsSymbolWithLocation;
    [Test]
    procedure FindsQualifiedMember;
    [Test]
    procedure FallsBackToSubstring;
    [Test]
    procedure ReportsMissingSymbol;
    /// <summary>#2610: find_symbol mit signature.</summary>
    [Test]
    procedure FindsRoutinesBySignature;
    [Test]
    procedure ShowsAncestorsAndDescendants;
    [Test]
    procedure OutlinesUnit;
    [Test]
    procedure DescribesComponent;
    [Test]
    procedure ReportsComponentWithoutSources;
    [Test]
    procedure ReadsRegistrations;
    [Test]
    procedure FindsUnitInPackage;
    /// <summary>#1123: Begründungen in get_declaration und get_rationale.</summary>
    [Test]
    procedure DeclarationListsRationale;
    [Test]
    procedure ListsRationaleOfUnitAndSymbol;
    /// <summary>#2426: Doku nur über dem Rumpf mit Herkunft; hints.xmlDocAtBody aus: ohne.</summary>
    [Test]
    procedure DeclarationShowsBodyDoc;
    [Test]
    procedure DeclarationShowsEffects;
    /// <summary>notifications/cancelled beendet auch die Suche nach Wirkungen (#4339).</summary>
    [Test]
    procedure CancelledRequestEndsEffects;
    /// <summary>#2426: Doku an Deklaration und Rumpf: der Rumpf erscheint als Anmerkung zur Umsetzung.</summary>
    [Test]
    procedure DeclarationShowsImplementationNote;
    /// <summary>#2426: &lt;inheritdoc/&gt; am Rumpf holt die Doku des Vorfahren.</summary>
    [Test]
    procedure DeclarationResolvesInheritDocAtBody;
    [Test]
    procedure KindNamesAndHierarchyFollowLanguage;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.CurrentRequest,
  Atlas.Common.JsonRpc.CustomCancellation,
  Atlas.Common.Semantics.Rationale,
  Mcp.Internals.IndexTools,
  Atlas.Common.Localization.Texts;

const
  cBaseUnit =
    'unit Basis;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TTier = class'#10 +
    '  public'#10 +
    '    procedure Laut; virtual;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TTier.Laut; begin end;'#10 +
    'end.';
  cZooUnit =
    'unit Zoo;'#10 +
    'interface'#10 +
    'uses Basis;'#10 +
    'type'#10 +
    '  THund = class(TTier)'#10 +
    '    procedure Laut; override;'#10 +
    '  end;'#10 +
    '  TDackel = class(THund)'#10 +
    '  end;'#10 +
    'const'#10 +
    '  MaxHunde = 3;'#10 +
    'implementation'#10 +
    'procedure THund.Laut; begin end;'#10 +
    'end.';

const
  cKnopfFile = 'C:\P\Knopf.pas';
  cKnopfUnit =
    'unit Knopf;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TNotifyEvent = procedure(Sender: TObject) of object;'#10 +
    '  TBasisKnopf = class(TObject)'#10 +
    '  published'#10 +
    '    property Tag: Integer read FTag write FTag default 0;'#10 +
    '  end;'#10 +
    '  TKnopf = class(TBasisKnopf)'#10 +
    '  published'#10 +
    '    property Caption: string read FCaption write FCaption;'#10 +
    '    property OnClick: TNotifyEvent read FOnClick write FOnClick;'#10 +
    '  end;'#10 +
    'procedure Register;'#10 +
    'implementation'#10 +
    'procedure Register;'#10 +
    'begin'#10 +
    '  RegisterComponents(''Beispiele'', [TKnopf]);'#10 +
    'end;'#10 +
    'end.';

const
  cKasseFile = 'C:\P\Kasse.pas';
  cKasseUnit =
    'unit Kasse;'#10 +
    '// NOTE: Siehe ADR-0007.'#10 +
    'interface'#10 +
    'type'#10 +
    '  TKasse = class'#10 +
    '    // WHY: Rundet kaufmaennisch, siehe #312.'#10 +
    '    procedure Buche;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKasse.Buche;'#10 +
    'begin'#10 +
    '  // HACK: Umgeht einen Fehler der RTL.'#10 +
    '  // TODO: Aufraeumen.'#10 +
    'end;'#10 +
    'end.';

function KasseTools: TMcpIndexTools;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cKasseUnit, cKasseFile, nil));
  Result := TMcpIndexTools.Create(mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cKasseUnit;
      Result := SameText(AFileName, cKasseFile);
    end);
end;

function NewTools: TMcpIndexTools;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cBaseUnit, 'C:\P\Basis.pas', nil));
  mIndex.AddUnit(TIndexExtractor.ExtractText(cZooUnit, 'C:\P\Zoo.pas', nil));
  Result := TMcpIndexTools.Create(mIndex, nil);
end;

{ TMcpIndexToolsTests }

procedure TMcpIndexToolsTests.FindsSymbolWithLocation;
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := NewTools;
  try
    mText := mTools.FindSymbol('THund');
    Assert.Contains(mText, 'THund (Klasse');
    Assert.Contains(mText, 'Unit Zoo, C:\P\Zoo.pas:5');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.FindsQualifiedMember;
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := NewTools;
  try
    mText := mTools.FindSymbol('THund.Laut');
    Assert.Contains(mText, 'THund.Laut (Methode');
    Assert.DoesNotContain(mText, 'TTier.Laut');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.FindsRoutinesBySignature;
const
  cUnit =
    'unit Pfade;'#10 +
    'interface'#10 +
    'function SplitPaths(const AText, ASep: string): TArray<string>;'#10 +
    'function Zaehle(ACount: Integer; const AText: string): Integer;'#10 +
    'implementation'#10 +
    'end.';
var
  mIndex: ISymbolIndex;
  mTools: TMcpIndexTools;
  mText: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, 'C:\P\Pfade.pas', nil));
  mTools := TMcpIndexTools.Create(mIndex, nil);
  try
    mText := mTools.FindSignature('fn(string, string): TArray<string>', False);
    Assert.StartsWith('1 Routinen mit passender Signatur zu fn(string, string): TArray<string>:', mText);
    Assert.Contains(mText, 'SplitPaths – function SplitPaths(const AText, ASep: string): ');
    Assert.Contains(mText, ' – Unit Pfade, C:\P\Pfade.pas:3 (genau)');
    Assert.StartsWith('Keine Routine', mTools.FindSignature('fn(string, Integer): Integer', False));
    Assert.Contains(mTools.FindSignature('fn(string, Integer): Integer', True), 'Zaehle');
    Assert.StartsWith('Muster ungültig (Spalte 10)', mTools.FindSignature('fn(string', False));
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.FallsBackToSubstring;
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := NewTools;
  try
    mText := mTools.FindSymbol('hunde');
    Assert.Contains(mText, 'ähnliche Namen');
    Assert.Contains(mText, 'MaxHunde (Konstante');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.ReportsMissingSymbol;
var
  mTools: TMcpIndexTools;
begin
  mTools := NewTools;
  try
    Assert.Contains(mTools.FindSymbol('TKatze'), 'Kein Symbol "TKatze"');
    Assert.Contains(mTools.TypeHierarchy('TKatze'), 'Kein Typ "TKatze"');
    Assert.Contains(mTools.UnitOutline('Garten'), 'nicht im Index');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.ShowsAncestorsAndDescendants;
var
  mTools: TMcpIndexTools;
  mText, mAncestors, mDescendants: string;
begin
  mTools := NewTools;
  try
    mText := mTools.TypeHierarchy('THund');
    mAncestors := Copy(mText, Pos('Vorfahren:', mText), Pos('Nachfahren:', mText) - Pos('Vorfahren:', mText));
    mDescendants := Copy(mText, Pos('Nachfahren:', mText), MaxInt);
    Assert.Contains(mAncestors, 'TTier (Klasse');
    Assert.Contains(mDescendants, 'TDackel (Klasse');
    mText := mTools.TypeHierarchy('TTier');
    mDescendants := Copy(mText, Pos('Nachfahren:', mText), MaxInt);
    Assert.Contains(mDescendants, '  - THund');
    Assert.Contains(mDescendants, '    - TDackel', 'Enkel eingerückt');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.OutlinesUnit;
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := NewTools;
  try
    mText := mTools.UnitOutline('Zoo');
    Assert.Contains(mText, 'unit Zoo – C:\P\Zoo.pas');
    Assert.Contains(mText, 'uses (interface): Basis');
    Assert.Contains(mText, 'Klasse THund(TTier) – Zeile 5');
    Assert.Contains(mText, 'Methode THund.Laut');
    Assert.Contains(mTools.UnitOutline('C:\P\Basis.pas'), 'unit Basis');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.DescribesComponent;
var
  mIndex: ISymbolIndex;
  mTools: TMcpIndexTools;
  mText: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cKnopfUnit, cKnopfFile, nil));
  mTools := TMcpIndexTools.Create(mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := SameText(AFileName, cKnopfFile);
      if Result then
      begin
        AText := cKnopfUnit;
      end;
    end);
  try
    mTools.PackageOf :=
      function(const AUnitName: string): string
      begin
        if SameText(AUnitName, 'Knopf') then
        begin
          Result := 'BeispielPaket';
        end
        else
        begin
          Result := '';
        end;
      end;
    mText := mTools.ComponentInfo('TKnopf');
    Assert.Contains(mText, 'Vorfahren: TKnopf → TBasisKnopf → TObject');
    Assert.Contains(mText, 'Registrierung (Palettenseite): Beispiele');
    Assert.Contains(mText, 'Package: BeispielPaket');
    Assert.Contains(mText, '  Caption: string');
    Assert.Contains(mText, '  Tag: Integer default 0 (aus TBasisKnopf)');
    Assert.Contains(mText, '  OnClick: TNotifyEvent – Signatur (Sender: TObject)');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.ReportsComponentWithoutSources;
var
  mTools: TMcpIndexTools;
begin
  mTools := NewTools;
  try
    Assert.Contains(mTools.ComponentInfo('TButton'), 'Keine Quellen');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.ReadsRegistrations;
var
  mItems: TArray<TComponentRegistration>;
begin
  mItems := TMcpIndexTools.Registrations(
    'RegisterComponents(''Standard'', [TA, TB]);'#10'registercomponents(''Extra'', [TC]);');
  Assert.AreEqual(3, Integer(Length(mItems)));
  Assert.AreEqual('Standard', mItems[1].Page);
  Assert.AreEqual('TB', mItems[1].ClassName);
  Assert.AreEqual('Extra', mItems[2].Page);
end;

procedure TMcpIndexToolsTests.FindsUnitInPackage;
const
  cDpk = 'package Paket;'#10'requires rtl;'#10'contains'#10 +
    '  Knopf in ''Source\Knopf.pas'','#10'  Leiste;'#10'end.';
begin
  Assert.IsTrue(TMcpIndexTools.PackageContains(cDpk, 'Knopf'));
  Assert.IsTrue(TMcpIndexTools.PackageContains(cDpk, 'leiste'));
  Assert.IsFalse(TMcpIndexTools.PackageContains(cDpk, 'Paket'));
end;

procedure TMcpIndexToolsTests.DeclarationListsRationale;
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := KasseTools;
  try
    mText := mTools.Declaration('TKasse.Buche');
    Assert.Contains(mText, 'Begründungen:');
    Assert.Contains(mText, '- WHY (Zeile 6): Rundet kaufmaennisch, siehe #312.');
    Assert.Contains(mText, '- HACK (Zeile 12): Umgeht einen Fehler der RTL.');
    Assert.DoesNotContain(mText, '- TODO');
    // hints.rationale aus: kein Abschnitt.
    mTools.RationaleOptionsFunc :=
      function: TRationaleOptions
      begin
        Result := TRationaleOptions.Default;
        Result.Enabled := False;
      end;
    Assert.DoesNotContain(mTools.Declaration('TKasse.Buche'), 'Begründungen');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.ListsRationaleOfUnitAndSymbol;
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := KasseTools;
  try
    mText := mTools.Rationale('Kasse', '');
    Assert.Contains(mText, 'unit Kasse');
    Assert.Contains(mText, '- NOTE (Zeile 2): Siehe ADR-0007.');
    Assert.Contains(mText, 'C:\P\Kasse.pas:7');
    Assert.Contains(mText, '- HACK (Zeile 12)');
    Assert.DoesNotContain(mText, 'TODO');
    mText := mTools.Rationale('', 'TKasse.Buche');
    Assert.Contains(mText, '- WHY (Zeile 6)');
    Assert.Contains(mText, '- HACK (Zeile 12)');
    Assert.AreEqual('Keine Begründungen zu "TKasse".', mTools.Rationale('', 'TKasse'));
    Assert.AreEqual('Genau eins von "unit" und "name" angeben.', mTools.Rationale('Kasse', 'TKasse'));
    Assert.AreEqual('Unit "Fehlt" nicht im Index.', mTools.Rationale('Fehlt', ''));
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.DeclarationShowsBodyDoc;
const
  cFile = 'C:\P\Rumpf.pas';
  cUnit =
    'unit Rumpf;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TRechner = class'#10 +
    '    procedure Rechne(A: Integer);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    '/// <summary>Rechnet am Rumpf.</summary>'#10 +
    'procedure TRechner.Rechne(A: Integer);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
var
  mIndex: ISymbolIndex;
  mTools: TMcpIndexTools;
  mText: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
  mTools := TMcpIndexTools.Create(mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnit;
      Result := SameText(AFileName, cFile);
    end);
  try
    mText := mTools.Declaration('TRechner.Rechne');
    Assert.Contains(mText, 'Rechnet am Rumpf.');
    Assert.Contains(mText, 'Doku am Rumpf · C:\P\Rumpf.pas:9');
    mTools.XmlDocAtBodyFunc :=
      function: Boolean
      begin
        Result := False;
      end;
    mText := mTools.Declaration('TRechner.Rechne');
    Assert.DoesNotContain(mText, 'Rechnet am Rumpf.');
    Assert.DoesNotContain(mText, 'Doku am Rumpf');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.DeclarationShowsEffects;
const
  cFile = 'C:\P\Wirkung.pas';
  cUnit =
    'unit Wirkung;'#10 +
    'interface'#10 +
    'procedure Warte;'#10 +
    'procedure Laden;'#10 +
    'implementation'#10 +
    'procedure Warte;'#10 +
    'begin'#10 +
    '  Sleep(10);'#10 +
    'end;'#10 +
    'procedure Laden;'#10 +
    'begin'#10 +
    '  Warte;'#10 +
    'end;'#10 +
    'end.';
var
  mIndex: ISymbolIndex;
  mTools: TMcpIndexTools;
  mText: string;
begin
  // Wirkungen (#3928) auch für Assistenten: Zeile mit Weg und erster Stelle unter der Deklaration.
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnit, cFile, nil));
  mTools := TMcpIndexTools.Create(mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cUnit;
      Result := SameText(AFileName, cFile);
    end);
  try
    mText := mTools.Declaration('Laden');
    Assert.Contains(mText, 'Warte → Sleep');
    Assert.Contains(mText, 'Wirkung.pas:8');
    mTools.EffectsFunc :=
      function: Boolean
      begin
        Result := False;
      end;
    Assert.DoesNotContain(mTools.Declaration('Laden'), 'Sleep');
  finally
    mTools.Free;
  end;
end;

/// <summary>Werkzeuge über der einen Unit AUnit in AFile.</summary>
function SingleUnitTools(const AUnit, AFile: string): TMcpIndexTools;
var
  mIndex: ISymbolIndex;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(AUnit, AFile, nil));
  Result := TMcpIndexTools.Create(mIndex,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := AUnit;
      Result := SameText(AFileName, AFile);
    end);
end;

procedure TMcpIndexToolsTests.CancelledRequestEndsEffects;
const
  cFile = 'C:\P\Warten.pas';
  cUnit =
    'unit Warten;'#10 +
    'interface'#10 +
    'procedure Warte;'#10 +
    'implementation'#10 +
    'procedure Warte;'#10 +
    'begin'#10 +
    '  Sleep(10);'#10 +
    'end;'#10 +
    'end.';
var
  mTools: TMcpIndexTools;
  mToken: IJsonRpcCancellationToken;
  mPrevious: Pointer;
begin
  mToken := TJsonRpcCancellations.WithReason(nil,
    function(out AClass: ExceptClass): string
    begin
      AClass := EJsonRpcRequestCancelled;
      Result := 'abgebrochen';
    end);
  mTools := SingleUnitTools(cUnit, cFile);
  try
    mPrevious := TJsonRpcCurrentRequest.Enter(mToken);
    try
      Assert.WillRaise(
        procedure
        begin
          mTools.Declaration('Warte');
        end, EJsonRpcRequestCancelled);
    finally
      TJsonRpcCurrentRequest.Leave(mPrevious);
    end;
    Assert.Contains(mTools.Declaration('Warte'), 'Sleep', 'ohne Anfrage');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.DeclarationShowsImplementationNote;
const
  cFile = 'C:\P\Beide.pas';
  cUnit =
    'unit Beide;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TRechner = class'#10 +
    '    /// <summary>Rechnet oben.</summary>'#10 +
    '    procedure Rechne;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    '/// <summary>Rechnet mit Cache.</summary>'#10 +
    'procedure TRechner.Rechne;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := SingleUnitTools(cUnit, cFile);
  try
    mText := mTools.Declaration('TRechner.Rechne');
    Assert.Contains(mText, 'Anmerkung zur Umsetzung (Rumpf): Rechnet mit Cache.');
    Assert.DoesNotContain(mText, 'Doku am Rumpf');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.DeclarationResolvesInheritDocAtBody;
const
  cFile = 'C:\P\Erbe.pas';
  cUnit =
    'unit Erbe;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TTier = class'#10 +
    '    /// <summary>Macht Laerm.</summary>'#10 +
    '    procedure Laut; virtual;'#10 +
    '  end;'#10 +
    '  THund = class(TTier)'#10 +
    '    procedure Laut; override;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TTier.Laut;'#10 +
    'begin'#10 +
    'end;'#10 +
    '/// <inheritdoc/>'#10 +
    'procedure THund.Laut;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
var
  mTools: TMcpIndexTools;
  mText: string;
begin
  mTools := SingleUnitTools(cUnit, cFile);
  try
    mText := mTools.Declaration('THund.Laut');
    Assert.Contains(mText, 'Macht Laerm.');
    Assert.Contains(mText, 'Doku am Rumpf · C:\P\Erbe.pas:16');
  finally
    mTools.Free;
  end;
end;

procedure TMcpIndexToolsTests.KindNamesAndHierarchyFollowLanguage;
var
  mIndex: ISymbolIndex;
  mTools: TMcpIndexTools;
  mText: string;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText('unit U;'#10'interface'#10'type'#10 +
    '  TA = class(TObject, IInterface)'#10'  end;'#10'implementation'#10'end.', 'C:\P\U.pas', nil));
  mTools := TMcpIndexTools.Create(mIndex, nil);
  TAtlasLocale.Use(TTextLanguage.English);
  try
    Assert.AreEqual('Type', TMcpIndexTools.KindName(TIndexSymbolKind.TypeAlias));
    Assert.AreEqual('Constant', TMcpIndexTools.KindName(TIndexSymbolKind.Constant));
    Assert.AreEqual('Method', TMcpIndexTools.KindName(TIndexSymbolKind.Method));
    mText := mTools.TypeHierarchy('TA');
  finally
    TAtlasLocale.Use(TTextLanguage.German);
    mTools.Free;
  end;
  Assert.Contains(mText, 'Implements/extends: IInterface');
  Assert.AreEqual('Methode', TMcpIndexTools.KindName(TIndexSymbolKind.Method));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpIndexToolsTests);

end.
