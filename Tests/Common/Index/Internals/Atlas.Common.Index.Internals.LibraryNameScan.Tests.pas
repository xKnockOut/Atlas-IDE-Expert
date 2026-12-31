/// <summary>Tests für das schnelle Lesen der interface-Namen einer Bibliotheks-Unit (#4020): Typen, Routinen,
/// Konstanten, Variablen und Enum-Werte auf oberster Ebene; keine Mitglieder, nichts aus dem
/// implementation-Teil.</summary>
unit Atlas.Common.Index.Internals.LibraryNameScan.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>Lesen des interface-Teils ohne Parser.</summary>
  [TestFixture]
  TLibraryNameScanTests = class
  private
    /// <summary>Namen aus dem interface-Teil von AInterface (ohne Unit-Kopf) als "Art:Name", durch Komma getrennt.
    /// </summary>
    function NamesOf(const AInterface: string): string; overload;
    /// <summary>Wie oben mit den Symbolen und Include-Dateien aus ASource.</summary>
    function NamesOf(const AInterface: string; const ASource: TPascalSource): string; overload;
    /// <summary>Helfer aus dem interface-Teil als "Name>Ziel:Art:Mitglied,…", durch Leerzeichen getrennt.</summary>
    function HelpersOf(const AInterface: string): string;
  public
    /// <summary>Typen, Konstanten, Variablen und Routinen mit ihrer Art.</summary>
    [Test]
    procedure ReadsSectionsOfTheInterfacePart;
    /// <summary>Ab implementation zählt nichts mehr.</summary>
    [Test]
    procedure StopsAtImplementation;
    /// <summary>Eine Kommentar- oder Textzeile, die mit implementation beginnt, beendet den interface-Teil nicht.
    /// </summary>
    [Test]
    procedure CommentLineIsNoImplementation;
    /// <summary>Mitglieder von Klassen, Records und Interfaces sind keine Namen der Unit.</summary>
    [Test]
    procedure SkipsMembersOfStructuredTypes;
    /// <summary>Vorwärtsdeklaration und class(TBasis); haben keinen Rumpf, der folgende Typ zählt.</summary>
    [Test]
    procedure ForwardAndShortClassesHaveNoBody;
    /// <summary>Enum-Werte zählen, unter {$SCOPEDENUMS ON} nicht.</summary>
    [Test]
    procedure EnumValuesUnlessScoped;
    /// <summary>Werte einer Aufzählung ohne Typnamen (in set of, array of oder an einer Variablen) zählen ebenso.
    /// </summary>
    [Test]
    procedure AnonymousEnumValuesCount;
    /// <summary>Namen im Ausdruck eines Enum-Werts sind keine Werte.</summary>
    [Test]
    procedure NamesInValueExpressionsAreNoValues;
    /// <summary>Direktiven hinter einer Routine (overload, stdcall) sind keine Namen.</summary>
    [Test]
    procedure RoutineDirectivesAreNoNames;
    /// <summary>Prozedurale Typen, auch mit of object, bleiben Typen.</summary>
    [Test]
    procedure ProceduralTypesStayTypes;
    /// <summary>Generische Typen stehen ohne ihre Typparameter.</summary>
    [Test]
    procedure GenericTypesWithoutParameters;
    /// <summary>Ohne Symbole gilt nur der erste Zweig einer Bedingung.</summary>
    [Test]
    procedure OnlyFirstConditionalBranch;
    /// <summary>Mit Symbolen gilt der Zweig, den der Compiler nähme, auch verschachtelt und ohne passenden Zweig.
    /// </summary>
    [Test]
    procedure BranchFollowsDefines;
    /// <summary>Unbekannte Bedingung: nur der erste Zweig, sonst zerfiele die Klammerung der Rümpfe.</summary>
    [Test]
    procedure UnknownConditionTakesFirstBranch;
    /// <summary>Symbole aus einer Include-Datei zählen; fehlt sie, gilt der erste Zweig.</summary>
    [Test]
    procedure IncludeDecidesBranch;
    /// <summary>Öffentliche Mitglieder eines Helfers mit Zieltyp; private, Felder und innere Typen nicht.</summary>
    [Test]
    procedure ReadsHelperMembers;
    /// <summary>Ein Mitglied, das Helper heißt, und ein Zeiger auf einen Typ Helper machen keinen Helfer.</summary>
    [Test]
    procedure MemberNamedHelperIsNoHelper;
    /// <summary>Die Einschränkung &lt;T: record&gt; einer Methode öffnet keinen Rumpf.</summary>
    [Test]
    procedure RecordConstraintOpensNoBody;
    /// <summary>Ein Helfer ohne end hört am implementation-Teil auf, auch wenn das Wort eingerückt ist.</summary>
    [Test]
    procedure HelperWithoutEndStopsAtImplementation;
    /// <summary>Zu einer Routine gehören Kopf in einer Zeile und Zeilennummer.</summary>
    [Test]
    procedure RoutineSignatureAndLine;
    /// <summary>Klammern im Wert einer typisierten Konstanten beenden sie nicht.</summary>
    [Test]
    procedure TypedConstantsWithParentheses;
    [Test]
    procedure GenericTypeWithoutSpaceBeforeEquals;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Index.Internals.LibraryNameScan;

const
  cKindNames: array[TIndexSymbolKind] of string = ('class', 'object', 'record', 'interface', 'helper', 'enum',
    'type', 'value', 'const', 'var', 'field', 'property', 'method', 'constructor', 'routine');

{ TLibraryNameScanTests }

/// <summary>ANames als "Art:Name", durch Komma getrennt.</summary>
function Listed(const ANames: TArray<TLibraryName>): string;
var
  mName: TLibraryName;
begin
  Result := '';
  for mName in ANames do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + cKindNames[mName.Kind] + ':' + mName.Name;
  end;
end;

/// <summary>Unit U mit dem interface-Teil AInterface.</summary>
function UnitText(const AInterface: string): string;
begin
  Result := 'unit U;'#13#10'interface'#13#10 + AInterface + #13#10'implementation'#13#10'end.';
end;

/// <summary>Symbole von Win64 ohne Include-Dateien.</summary>
function Win64Source: TPascalSource;
begin
  Result := Default(TPascalSource);
  Result.FileName := 'C:\Lib\U.pas';
  Result.Defines := TPascalPreprocessor.PredefinedSymbols('Win64', 37.0);
end;

function TLibraryNameScanTests.NamesOf(const AInterface: string): string;
begin
  Result := NamesOf(AInterface, Default(TPascalSource));
end;

function TLibraryNameScanTests.NamesOf(const AInterface: string; const ASource: TPascalSource): string;
begin
  Result := Listed(TLibraryNameScan.Scan(UnitText(AInterface), ASource).Names);
end;

function TLibraryNameScanTests.HelpersOf(const AInterface: string): string;
var
  mHelper: TLibraryHelper;
begin
  Result := '';
  for mHelper in TLibraryNameScan.Scan(UnitText(AInterface), Default(TPascalSource)).Helpers do
  begin
    Result := Result + mHelper.Name + '>' + mHelper.Target + ':' + Listed(mHelper.Members) + ' ';
  end;
end;

procedure TLibraryNameScanTests.BranchFollowsDefines;
begin
  Assert.AreEqual('routine:NurWindows,routine:Nur64,routine:Immer',
    NamesOf('{$IFDEF POSIX}'#13#10'procedure NurPosix;'#13#10'{$ELSE}'#13#10'procedure NurWindows;'#13#10 +
    '{$IFDEF WIN32}'#13#10'procedure Nur32;'#13#10'{$ELSE}'#13#10'procedure Nur64;'#13#10'{$ENDIF}'#13#10 +
    '{$ENDIF}'#13#10'{$IFDEF LINUX}procedure NurLinux;{$ENDIF}'#13#10 +
    '{$IFDEF MSWINDOWS}{$ELSE}procedure Nie;{$ENDIF}'#13#10'procedure Immer;', Win64Source));
end;

procedure TLibraryNameScanTests.UnknownConditionTakesFirstBranch;
begin
  Assert.AreEqual('class:TImmer,routine:Danach',
    NamesOf('type'#13#10'{$IF Unbekannt > 3} TImmer = class(TA) {$ELSE} TImmer = class(TB) {$IFEND}'#13#10 +
    '  procedure Tu;'#13#10'end;'#13#10'procedure Danach;', Win64Source));
end;

procedure TLibraryNameScanTests.IncludeDecidesBranch;
const
  cText = '{$I lib.inc}'#13#10'{$IFDEF NEU}procedure Neu;{$ELSE}procedure Alt;{$ENDIF}';
var
  mSource: TPascalSource;
begin
  mSource := Win64Source;
  Assert.AreEqual('routine:Neu', NamesOf(cText, mSource), 'Include-Datei fehlt');
  mSource.ResolveInclude :=
    function(const AName, AFromFile: string; out AFileName, AText: string): Boolean
    begin
      AFileName := 'C:\Lib\lib.inc';
      AText := '{$DEFINE ALT}';
      Result := True;
    end;
  Assert.AreEqual('routine:Alt', NamesOf(cText, mSource), 'NEU ist nicht gesetzt');
end;

procedure TLibraryNameScanTests.ReadsHelperMembers;
begin
  Assert.AreEqual('TListHelper>System.Classes.TStrings:method:Mehr,constructor:Neu,const:cWert,property:Items,method:Zuletzt ',
    HelpersOf('type TListHelper = class helper(TBasisHelper) for System.Classes.TStrings'#13#10 +
    'private function GetX: Integer;'#13#10'  const cInnen = 1;'#13#10 +
    'public'#13#10'  type TInnen = class A: Integer; procedure Nein; end;'#13#10'  class var FZahl: Integer;'#13#10 +
    '  [Attr(1)] function Mehr(A: Integer): Integer; overload; inline;'#13#10'  function Mehr: Integer; overload;'#13#10 +
    '  constructor Neu;'#13#10'  const cWert = 2;'#13#10 +
    '  property Items[I: Integer]: Integer read GetX; default;'#13#10'strict private procedure Geheim;'#13#10 +
    'public class procedure Zuletzt; static;'#13#10'end;'#13#10'procedure Danach;'));
  Assert.AreEqual('TTextHelper>string:method:Laenge ',
    HelpersOf('type TTextHelper = record helper for string function Laenge: Integer; end;'));
  Assert.AreEqual('helper:TTextHelper,routine:Danach',
    NamesOf('type TTextHelper = record helper for string function Laenge: Integer; end;'#13#10'procedure Danach;'));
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
    ' procedure Aussen; begin end; end.', Default(TPascalSource)).Names;
  Assert.AreEqual(1, Integer(Length(mNames)));
  Assert.AreEqual('Aussen', mNames[0].Name);
end;

procedure TLibraryNameScanTests.CommentLineIsNoImplementation;
begin
  Assert.AreEqual('class:TGrid', Listed(TLibraryNameScan.Scan('{ Unit U'#13#10'  This unit contains the'#13#10 +
    'implementation of the grid.'#13#10'}'#13#10 + UnitText('type'#13#10'  TGrid = class'#13#10'  end;'),
    Default(TPascalSource)).Names), 'Kopfkommentar');
  Assert.AreEqual('routine:Vor,routine:Nach', NamesOf('procedure Vor;'#13#10'(* siehe'#13#10'implementation *)'#13#10 +
    'procedure Nach;'), 'Kommentar im interface-Teil');
  Assert.AreEqual('const:cText,routine:Nach', NamesOf('const cText = '''''''#13#10'implementation'#13#10''''''';'#13#10 +
    'procedure Nach;'), 'mehrzeiliger String');
  Assert.AreEqual('routine:Vor', NamesOf('procedure Vor;'#13#10'// Ende'), 'Zeilenkommentar davor');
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

procedure TLibraryNameScanTests.AnonymousEnumValuesCount;
begin
  Assert.AreEqual('type:TFlags,value:rfAll,value:rfCase,type:TFeld,value:feA,value:feB,routine:Danach',
    NamesOf('type TFlags = set of (rfAll, rfCase);'#13#10 +
    'TFeld = packed array[0..1, Boolean] of array of (feA, feB);'#13#10'procedure Danach;'), 'Typ');
  Assert.AreEqual('type:TFlags,type:TOffen,value:ofA',
    NamesOf('type'#13#10'{$SCOPEDENUMS ON}'#13#10'TFlags = set of (Eins, Zwei);'#13#10'{$SCOPEDENUMS OFF}'#13#10 +
    'TOffen = set of (ofA);'), 'SCOPEDENUMS');
  Assert.AreEqual('var:GEins,var:GZwei,value:zuAn,value:zuAus,var:GMenge,value:meA,var:GZahl',
    NamesOf('var GEins, GZwei: (zuAn, zuAus);'#13#10'GMenge: set of (meA) = [];'#13#10'GZahl: Integer = (1 + cEins);'),
    'Variable');
end;

procedure TLibraryNameScanTests.NamesInValueExpressionsAreNoValues;
begin
  Assert.AreEqual('enum:TE,value:eA,value:eB,value:eC,value:eD,const:cNach',
    NamesOf('type TE = (eA = Ord(cX), eB = Max(cY, cZ), eC = Ord(cL[cM, cN]) + (cO), eD);'#13#10'const cNach = 1;'));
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

procedure TLibraryNameScanTests.MemberNamedHelperIsNoHelper;
const
  cText = 'type TFoo = record Helper: TBar; end;'#13#10'TBaz = class Helper: Integer; end;'#13#10 +
    'PHelper = ^Helper;'#13#10'const cNach = 1;';
begin
  Assert.AreEqual('record:TFoo,class:TBaz,type:PHelper,const:cNach', NamesOf(cText));
  Assert.AreEqual('', HelpersOf(cText));
end;

procedure TLibraryNameScanTests.RecordConstraintOpensNoBody;
const
  cText = 'type TFoo = class'#13#10'class function Parse<T: record>(const A: string): T; static;'#13#10 +
    'procedure Zwei<K: record; V: class; W: record, constructor>(A: K); end;'#13#10 +
    'TFooHelfer = class helper for TFoo function Mehr<T: record>: T; procedure Tu; end;'#13#10 +
    'function Danach: Integer;';
begin
  Assert.AreEqual('class:TFoo,helper:TFooHelfer,routine:Danach', NamesOf(cText));
  Assert.AreEqual('TFooHelfer>TFoo:method:Mehr,method:Tu ', HelpersOf(cText));
end;

procedure TLibraryNameScanTests.HelperWithoutEndStopsAtImplementation;
var
  mUnit: TLibraryNameUnit;
begin
  mUnit := TLibraryNameScan.Scan('unit U;'#13#10'interface'#13#10'type'#13#10 +
    'TFooHelfer = class helper for TFoo procedure Tu;'#13#10'  implementation'#13#10'procedure Nie; begin end;'#13#10 +
    'end.', Default(TPascalSource));
  Assert.AreEqual('helper:TFooHelfer', Listed(mUnit.Names));
  Assert.AreEqual('method:Tu', Listed(mUnit.Helpers[0].Members));
end;

procedure TLibraryNameScanTests.RoutineSignatureAndLine;
var
  mNames: TArray<TLibraryName>;
begin
  mNames := TLibraryNameScan.Scan('unit U;'#13#10'interface'#13#10'type TA = Integer;'#13#10 +
    'function Add(A,'#13#10'  B: Integer): Integer; overload;'#13#10'implementation'#13#10'end.',
    Default(TPascalSource)).Names;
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

procedure TLibraryNameScanTests.GenericTypeWithoutSpaceBeforeEquals;
begin
  Assert.AreEqual('class:TFoo,class:TBar,routine:Los',
    NamesOf('type'#13#10'  TFoo<T>=class'#13#10'    A: T;'#13#10'  end;'#13#10 +
    '  TBar<T: IList<Integer>>=class end;'#13#10'procedure Los;'));
end;

end.
