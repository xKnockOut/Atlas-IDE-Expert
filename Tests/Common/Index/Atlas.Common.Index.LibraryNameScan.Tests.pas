unit Atlas.Common.Index.LibraryNameScan.Tests;

// Tests für das schnelle Lesen der interface-Namen einer Bibliotheks-Unit (#4020): Typen, Routinen, Konstanten,
// Variablen und Enum-Werte auf oberster Ebene; keine Mitglieder, nichts aus dem implementation-Teil.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TLibraryNameScanTests = class
  private
    /// <summary>Namen aus dem interface-Teil von AInterface (ohne Unit-Kopf) als "Art:Name", durch Komma getrennt.
    /// </summary>
    function NamesOf(const AInterface: string): string;
  public
    [Test]
    procedure ReadsSectionsOfTheInterfacePart;
    [Test]
    procedure StopsAtImplementation;
    [Test]
    procedure SkipsMembersOfStructuredTypes;
    [Test]
    procedure ForwardAndShortClassesHaveNoBody;
    [Test]
    procedure EnumValuesUnlessScoped;
    [Test]
    procedure RoutineDirectivesAreNoNames;
    [Test]
    procedure ProceduralTypesStayTypes;
    [Test]
    procedure GenericTypesWithoutParameters;
    [Test]
    procedure OnlyFirstConditionalBranch;
    [Test]
    procedure RoutineSignatureAndLine;
    [Test]
    procedure TypedConstantsWithParentheses;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.LibraryNameScan;

const
  cKindNames: array[TIndexSymbolKind] of string = ('class', 'object', 'record', 'interface', 'helper', 'enum',
    'type', 'value', 'const', 'var', 'field', 'property', 'method', 'constructor', 'routine');

{ TLibraryNameScanTests }

function TLibraryNameScanTests.NamesOf(const AInterface: string): string;
var
  mName: TLibraryName;
begin
  Result := '';
  for mName in TLibraryNameScan.Scan('unit U;'#13#10'interface'#13#10 + AInterface +
    #13#10'implementation'#13#10'end.') do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + cKindNames[mName.Kind] + ':' + mName.Name;
  end;
end;

procedure TLibraryNameScanTests.ReadsSectionsOfTheInterfacePart;
begin
  Assert.AreEqual('const:cMax,const:sHallo,type:TZahl,var:GZaehler,var:GZweiter,routine:Tu,routine:Rechne',
    NamesOf('uses System.SysUtils;'#13#10'const cMax = 10;'#13#10'resourcestring sHallo = ''Hallo'';'#13#10 +
    'type TZahl = Integer;'#13#10'var GZaehler, GZweiter: Integer;'#13#10'procedure Tu;'#13#10 +
    'function Rechne(A: Integer): Integer;'));
end;

procedure TLibraryNameScanTests.StopsAtImplementation;
var
  mNames: TArray<TLibraryName>;
begin
  mNames := TLibraryNameScan.Scan('unit U; interface procedure Aussen; implementation procedure Innen; begin end;' +
    ' procedure Aussen; begin end; end.');
  Assert.AreEqual(1, Integer(Length(mNames)));
  Assert.AreEqual('Aussen', mNames[0].Name);
end;

procedure TLibraryNameScanTests.SkipsMembersOfStructuredTypes;
begin
  Assert.AreEqual('class:TKunde,record:TPunkt,interface:IDienst,helper:TKundeHelfer,routine:Danach',
    NamesOf('type'#13#10'TKunde = class(TObject)'#13#10'private FName: string;'#13#10 +
    'type TInnen = class end;'#13#10'public class function Neu: TKunde; procedure Tu; property Name: string read FName;'#13#10 +
    'end;'#13#10'TPunkt = packed record X: Integer; case Byte of 0: (A: Integer); 1: (B: record C: Byte; end); end;'#13#10 +
    'IDienst = interface [''{00000000-0000-0000-0000-000000000000}''] procedure Rufe; end;'#13#10 +
    'TKundeHelfer = class helper for TKunde function Mehr: Integer; end;'#13#10'procedure Danach;'));
end;

procedure TLibraryNameScanTests.ForwardAndShortClassesHaveNoBody;
begin
  Assert.AreEqual('class:TVor,class:EMeinFehler,type:TVorKlasse,interface:IVor,const:cNach',
    NamesOf('type TVor = class;'#13#10'EMeinFehler = class(Exception);'#13#10'TVorKlasse = class of TVor;'#13#10 +
    'IVor = interface;'#13#10'TVor = class end;'#13#10'const cNach = 1;'));
end;

procedure TLibraryNameScanTests.EnumValuesUnlessScoped;
begin
  Assert.AreEqual('enum:TFarbe,value:fbRot,value:fbBlau,enum:TArt,type:TMenge',
    NamesOf('type TFarbe = (fbRot, fbBlau = 3);'#13#10'{$SCOPEDENUMS ON}'#13#10'TArt = (Eins, Zwei);'#13#10 +
    '{$SCOPEDENUMS OFF}'#13#10'TMenge = set of TFarbe;'));
end;

procedure TLibraryNameScanTests.RoutineDirectivesAreNoNames;
begin
  Assert.AreEqual('routine:ShellExecute,routine:Zwei,const:cDanach',
    NamesOf('function ShellExecute(hWnd: THandle; Operation: PChar): THandle; stdcall;'#13#10 +
    '  external ''shell32.dll'' name ''ShellExecuteW'';'#13#10'procedure Zwei; overload; inline;'#13#10 +
    'const cDanach = 2;'));
end;

procedure TLibraryNameScanTests.ProceduralTypesStayTypes;
begin
  Assert.AreEqual('type:TRueckruf,type:TEreignis,const:cWert',
    NamesOf('type TRueckruf = procedure(A: Integer);'#13#10'TEreignis = procedure(Sender: TObject) of object;'#13#10 +
    'const cWert = 1;'));
end;

procedure TLibraryNameScanTests.GenericTypesWithoutParameters;
begin
  Assert.AreEqual('record:TBox,class:TListe',
    NamesOf('type TBox<T> = record Wert: T; end;'#13#10'TListe<K, V: class> = class(TObject) end;'));
end;

procedure TLibraryNameScanTests.OnlyFirstConditionalBranch;
begin
  Assert.AreEqual('routine:NurWindows,class:TImmer',
    NamesOf('{$IFDEF MSWINDOWS}'#13#10'procedure NurWindows;'#13#10'{$ELSE}'#13#10'procedure NurPosix;'#13#10 +
    '{$ENDIF}'#13#10'type'#13#10'{$IF Defined(A)} TImmer = class(TA) {$ELSE} TImmer = class(TB) {$IFEND}'#13#10 +
    'end;'));
end;

procedure TLibraryNameScanTests.RoutineSignatureAndLine;
var
  mNames: TArray<TLibraryName>;
begin
  mNames := TLibraryNameScan.Scan('unit U;'#13#10'interface'#13#10'type TA = Integer;'#13#10 +
    'function Add(A,'#13#10'  B: Integer): Integer; overload;'#13#10'implementation'#13#10'end.');
  Assert.AreEqual(2, Integer(Length(mNames)));
  Assert.AreEqual(2, mNames[0].Line);
  Assert.AreEqual('', mNames[0].Signature);
  Assert.AreEqual(3, mNames[1].Line);
  Assert.AreEqual('function Add(A, B: Integer): Integer;', mNames[1].Signature);
end;

procedure TLibraryNameScanTests.TypedConstantsWithParentheses;
begin
  Assert.AreEqual('const:cPunkt,const:cListe,var:GDanach',
    NamesOf('const cPunkt: TPunkt = (X: 1; Y: 2);'#13#10'cListe: array[0..1] of string = (''a'', ''b'');'#13#10 +
    'var GDanach: Integer;'));
end;

end.
