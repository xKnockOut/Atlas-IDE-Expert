unit Atlas.Common.Scip.Internals.Declarations.Tests;

// Tests von TScipDeclarations (#4336): Symbole des Index und die eines inaktiven Zweigs an ihrer Stelle; ohne
// inaktive Zweige keine zusätzlichen Informationen. Im Dokument prüft sie Atlas.Common.Scip.Internals.Document.Tests.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TScipDeclarationsTests = class
  private
    /// <summary>Name und Rolle (davor "D " bei der Deklaration) an Zeile ALine, Spalte ACharacter der Unit W mit dem
    /// Text AText, dahinter mit | die Namen der zusätzlichen Symbolinformationen.</summary>
    function At(const AText: string; ALine, ACharacter: Integer): string;
  public
    /// <summary>Nur aktive Deklarationen: Name aus dem Index, sonst kein Treffer.</summary>
    [Test]
    procedure ActiveOnly;
    /// <summary>Deklaration nur im inaktiven Zweig: globaler Name und Symbolinformation.</summary>
    [Test]
    procedure InactiveOnly;
    /// <summary>Rumpf ist aktiv, seine Deklaration inaktiv: Definiert bleibt der Rumpf, es gibt keine zweite
    /// Symbolinformation.</summary>
    [Test]
    procedure ActiveBodyKeepsTheDefinition;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Scip.Contract,
  Atlas.Common.Scip.Internals.Declarations,
  Atlas.Common.Scip.Internals.Targets;

const
  cFile = 'C:\P\W.pas';

function TScipDeclarationsTests.At(const AText: string; ALine, ACharacter: Integer): string;
var
  mTable: TScipUnitTargets;
  mTree: TSyntaxTree;
  mDeclarations: TScipDeclarations;
  mTarget: TScipTarget;
  mInfo: TScipSymbolInformation;
begin
  Result := '';
  mDeclarations := nil;
  mTree := nil;
  mTable := TScipUnitTargets.Create(TIndexExtractor.ExtractText(AText, cFile, nil), '');
  try
    mTree := TSyntaxTreeCache.Parse(AText);
    mDeclarations := TScipDeclarations.Create(mTable, TIndexExtractor.Extract(mTree, cFile));
    if mDeclarations.Find(TTextPosition.Create(ALine, ACharacter), '', mTarget) then
    begin
      Result := StringOfChar(Char('D'), Ord(mTarget.IsDeclaration)) + ' ' + mTarget.Symbol;
    end;
    for mInfo in mDeclarations.Infos do
    begin
      Result := Result + '|' + mInfo.DisplayName;
    end;
    Result := Result.Replace('atlas delphi . . ', '');
  finally
    mDeclarations.Free;
    mTree.Free;
    mTable.Free;
  end;
end;

procedure TScipDeclarationsTests.ActiveOnly;
const
  cText = 'unit W;'#10'interface'#10'const'#10'  cWert = 1;'#10'implementation'#10'end.';
begin
  Assert.AreEqual('D W/cWert.', At(cText, 3, 2));
  Assert.AreEqual('', At(cText, 3, 3));
end;

procedure TScipDeclarationsTests.InactiveOnly;
const
  cText = 'unit W;'#10'interface'#10'{$IFDEF X}'#10'type'#10'  TTon = (tHoch);'#10'{$ENDIF}'#10'implementation'#10 +
    'end.';
begin
  Assert.AreEqual('D W/TTon#|TTon|tHoch', At(cText, 4, 2));
end;

procedure TScipDeclarationsTests.ActiveBodyKeepsTheDefinition;
const
  cText = 'unit W;'#10'interface'#10'{$IFDEF X}'#10'procedure Geh;'#10'{$ENDIF}'#10'implementation'#10 +
    'procedure Geh;'#10'begin'#10'end;'#10'end.';
begin
  Assert.AreEqual(' W/Geh().', At(cText, 3, 10));
  Assert.AreEqual('D W/Geh().', At(cText, 6, 10));
end;

initialization
  TDUnitX.RegisterTestFixture(TScipDeclarationsTests);

end.
