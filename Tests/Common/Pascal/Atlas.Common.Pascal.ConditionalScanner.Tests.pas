unit Atlas.Common.Pascal.ConditionalScanner.Tests;

// Abfragen und Definitionen bedingter Symbole in einer Datei und ihren Include-Dateien (#572).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConditionalScannerTests = class
  public
    [Test]
    procedure QueriesAndDefinitions;
    [Test]
    procedure DefinedInExpressionsWithRanges;
    [Test]
    procedure ParenthesisComments;
    [Test]
    procedure MultiLineExpression;
    [Test]
    procedure IncludeFilesAreRead;
    [Test]
    procedure MissingIncludeIsReported;
    [Test]
    procedure IncludeCycleEnds;
    [Test]
    procedure SwitchesAndMacrosAreNotIncludes;
    [Test]
    procedure DefinedListIsDistinct;
    [Test]
    procedure SplitNamesTheDirective;
    /// <summary>Zwischen Direktive und Name dürfen Tabs und Zeilenumbrüche stehen (#4631).</summary>
    [Test]
    procedure TabsAndLineBreaksSeparateNames;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.ConditionalScanner;

const
  cCrLf = #13#10;

/// <summary>Resolver über Paare aus Name und Text.</summary>
function Files(const APairs: TArray<string>): TIncludeResolver;
begin
  Result :=
    function(const AName, AFromFile: string; out AFileName, AText: string): Boolean
    var
      mIndex: Integer;
    begin
      Result := False;
      for mIndex := 0 to Length(APairs) div 2 - 1 do
      begin
        if SameText(APairs[mIndex * 2], AName) then
        begin
          AFileName := 'C:\P\' + AName;
          AText := APairs[mIndex * 2 + 1];
          Result := True;
        end;
      end;
    end;
end;

function Describe(const AScan: TConditionalScan): string;
var
  mSite: TConditionalSite;
begin
  Result := '';
  for mSite in AScan.Sites do
  begin
    Result := Result + Format('%s:%d:%s %d:%d-%d;', [mSite.Name, Ord(mSite.Kind), mSite.FileName,
      mSite.Range.StartPos.Line, mSite.Range.StartPos.Character, mSite.Range.EndPos.Character]);
  end;
end;

{ TConditionalScannerTests }

procedure TConditionalScannerTests.QueriesAndDefinitions;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$DEFINE alpha}' + cCrLf + '{$IFDEF Debug}' + cCrLf + '{$ELSE}' + cCrLf +
    '{$IFNDEF win64}{$ENDIF}' + cCrLf + '{$UNDEF alpha}', 'C:\P\U.pas', nil);
  Assert.AreEqual(4, Integer(Length(mScan.Sites)), Describe(mScan));
  Assert.AreEqual('ALPHA', mScan.Sites[0].Name);
  Assert.AreEqual(Ord(TConditionalSiteKind.Define), Ord(mScan.Sites[0].Kind));
  Assert.AreEqual('DEBUG', mScan.Sites[1].Name);
  Assert.AreEqual(Ord(TConditionalSiteKind.Query), Ord(mScan.Sites[1].Kind));
  Assert.AreEqual(Ord(TConditionalSiteKind.Query), Ord(mScan.Sites[2].Kind));
  Assert.AreEqual(Ord(TConditionalSiteKind.Undefine), Ord(mScan.Sites[3].Kind));
  Assert.AreEqual('C:\P\U.pas', mScan.Sites[1].FileName);
  Assert.IsFalse(mScan.Sites[1].Included);
  Assert.AreEqual(1, mScan.Sites[1].Range.StartPos.Line);
  Assert.AreEqual(8, mScan.Sites[1].Range.StartPos.Character, 'hinter {$IFDEF ');
  Assert.AreEqual(13, mScan.Sites[1].Range.EndPos.Character);
  Assert.AreEqual(0, Integer(Length(mScan.Missing)));
end;

procedure TConditionalScannerTests.DefinedInExpressionsWithRanges;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$IF Defined(A) and not Defined( B )}' + cCrLf + '{$ELSEIF defined(C)}', '', nil);
  Assert.AreEqual(3, Integer(Length(mScan.Sites)), Describe(mScan));
  Assert.AreEqual('A', mScan.Sites[0].Name);
  Assert.AreEqual(13, mScan.Sites[0].Range.StartPos.Character);
  Assert.AreEqual('B', mScan.Sites[1].Name);
  Assert.AreEqual(33, mScan.Sites[1].Range.StartPos.Character);
  Assert.AreEqual('C', mScan.Sites[2].Name);
  Assert.AreEqual(1, mScan.Sites[2].Range.StartPos.Line);
end;

procedure TConditionalScannerTests.ParenthesisComments;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('(*$IFDEF X*)', '', nil);
  Assert.AreEqual(1, Integer(Length(mScan.Sites)), Describe(mScan));
  Assert.AreEqual('X', mScan.Sites[0].Name);
  Assert.AreEqual(9, mScan.Sites[0].Range.StartPos.Character);
end;

procedure TConditionalScannerTests.MultiLineExpression;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$IF Defined(A) and' + cCrLf + '  Defined(B)}', '', nil);
  Assert.AreEqual(2, Integer(Length(mScan.Sites)), Describe(mScan));
  Assert.AreEqual(1, mScan.Sites[1].Range.StartPos.Line);
  Assert.AreEqual(10, mScan.Sites[1].Range.StartPos.Character);
end;

procedure TConditionalScannerTests.IncludeFilesAreRead;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$I common.inc}' + cCrLf + '{$IFDEF FROM_INC}{$ENDIF}', 'C:\P\U.pas',
    Files(['common.inc', '{$DEFINE FROM_INC}' + cCrLf + '{$IFDEF OTHER}']));
  Assert.AreEqual(3, Integer(Length(mScan.Sites)), Describe(mScan));
  Assert.AreEqual('FROM_INC', mScan.Sites[0].Name);
  Assert.AreEqual('C:\P\common.inc', mScan.Sites[0].FileName);
  Assert.IsTrue(mScan.Sites[0].Included);
  Assert.AreEqual('OTHER', mScan.Sites[1].Name);
  Assert.AreEqual(1, mScan.Sites[1].Range.StartPos.Line);
  Assert.AreEqual('C:\P\U.pas', mScan.Sites[2].FileName);
  Assert.AreEqual(1, Integer(Length(mScan.Defined)));
  Assert.AreEqual('FROM_INC', mScan.Defined[0]);
end;

procedure TConditionalScannerTests.MissingIncludeIsReported;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$I jedi.inc}{$INCLUDE ''other.inc''}', 'C:\P\U.pas', Files([]));
  Assert.AreEqual(2, Integer(Length(mScan.Missing)));
  Assert.AreEqual('jedi.inc', mScan.Missing[0]);
  Assert.AreEqual('other.inc', mScan.Missing[1]);
  mScan := TConditionalScanner.Scan('{$I jedi.inc}', 'C:\P\U.pas', nil);
  Assert.AreEqual(1, Integer(Length(mScan.Missing)), 'ohne Resolver bleibt jede Include-Datei ungelesen');
end;

procedure TConditionalScannerTests.IncludeCycleEnds;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$I a.inc}', 'C:\P\U.pas', Files(['a.inc', '{$DEFINE A}{$I b.inc}', 'b.inc',
    '{$DEFINE B}{$I a.inc}']));
  Assert.AreEqual(2, Integer(Length(mScan.Defined)), Describe(mScan));
  Assert.AreEqual(0, Integer(Length(mScan.Missing)));
end;

procedure TConditionalScannerTests.SwitchesAndMacrosAreNotIncludes;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$I+}{$I-}{$I %DATE%}', 'C:\P\U.pas', Files([]));
  Assert.AreEqual(0, Integer(Length(mScan.Missing)));
  Assert.AreEqual(0, Integer(Length(mScan.Sites)));
end;

procedure TConditionalScannerTests.DefinedListIsDistinct;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$DEFINE A}{$DEFINE a}{$DEFINE B}{$IFDEF C}', '', nil);
  Assert.AreEqual(2, Integer(Length(mScan.Defined)));
  Assert.AreEqual('A', mScan.Defined[0]);
  Assert.AreEqual('B', mScan.Defined[1]);
end;

procedure TConditionalScannerTests.SplitNamesTheDirective;
var
  mName: string;
  mNames: TArray<string>;
  mStarts: TArray<Integer>;
begin
  TConditionalScanner.Split('{$ifdef Foo}', mName, mNames, mStarts);
  Assert.AreEqual('IFDEF', mName);
  Assert.AreEqual(1, Integer(Length(mNames)));
  Assert.AreEqual('Foo', mNames[0]);
  Assert.AreEqual(9, mStarts[0]);
  TConditionalScanner.Split('{$R+}', mName, mNames, mStarts);
  Assert.AreEqual('R', mName);
  Assert.AreEqual(0, Integer(Length(mNames)));
  mNames := nil;
  mStarts := nil;
end;

procedure TConditionalScannerTests.TabsAndLineBreaksSeparateNames;
var
  mScan: TConditionalScan;
begin
  mScan := TConditionalScanner.Scan('{$IFDEF'#9'DEBUG}' + cCrLf + '{$ENDIF}' + cCrLf + '{$IFDEF' + cCrLf + 'TEST}' +
    cCrLf + '{$ENDIF}' + cCrLf + '{$IF Defined'#9'('#9'NEU)}' + cCrLf + '{$ENDIF}', '', nil);
  Assert.AreEqual(3, Integer(Length(mScan.Sites)), Describe(mScan));
  Assert.AreEqual('DEBUG', mScan.Sites[0].Name);
  Assert.AreEqual('TEST', mScan.Sites[1].Name);
  Assert.AreEqual('NEU', mScan.Sites[2].Name);
end;

end.
