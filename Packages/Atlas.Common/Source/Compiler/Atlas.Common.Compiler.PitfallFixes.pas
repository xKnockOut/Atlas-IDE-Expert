/// <summary>Sichere Korrekturen aus dem Fallenkatalog der Compilermeldungen (#2621), jeweils nur wenn ihre
/// Voraussetzung am Text erfüllt ist.</summary>
/// <remarks>
/// Sichere Korrekturen aus dem Fallenkatalog der Compilermeldungen (#2621, TCompilerPitfalls): System. vor
/// TMonitor., eine Unit ins uses des Abschnitts der Zeile, Exit([...]) als Result := [...]; Exit;. Jede Korrektur
/// prüft ihre Voraussetzung am Text und liefert sonst nichts; eine unsichere Korrektur bleibt beim Text des
/// Katalogs.</remarks>
unit Atlas.Common.Compiler.PitfallFixes;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Compiler.Pitfalls;

type
  TCompilerPitfallFixes = class
  public
    /// <summary>Änderungen der sicheren Korrektur von APitfall an Zeile ALine (ab 0) in AText (Baum ATree); False,
    /// wenn die Falle keine hat oder ihre Voraussetzung am Text fehlt.</summary>
    class function Edits(APitfall: TCompilerPitfall; const AText: string; ATree: TSyntaxTree; ALine: Integer;
      out AEdits: TArray<TTextEdit>): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Lines,
  Atlas.Text.Chars,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesEdits,
  Atlas.Common.Pascal.UsesClauses;

const
  cMonitor = 'TMonitor.';
  cSystem = 'System.';
  cExitArray = 'Exit([';

/// <summary>Gehört AChar zu einem (qualifizierten) Namen davor?</summary>
function IsNameChar(AChar: Char): Boolean;
begin
  Result := TTextChars.IsIdentChar(AChar) or (AChar = '.');
end;

/// <summary>TMonitor. ohne Namespace davor: System. einfügen.</summary>
function QualifyMonitor(const ALineText: string; ALine: Integer; out AEdits: TArray<TTextEdit>): Boolean;
var
  mStart: Integer;
begin
  AEdits := nil;
  mStart := Pos(cMonitor, ALineText);
  while mStart > 0 do
  begin
    if (mStart = 1) or not IsNameChar(ALineText[mStart - 1]) then
    begin
      AEdits := AEdits + [TTextEdit.Create(TTextRange.Create(ALine, mStart - 1, ALine, mStart - 1), cSystem)];
    end;
    mStart := PosEx(cMonitor, ALineText, mStart + 1);
  end;
  Result := AEdits <> nil;
end;

/// <summary>AUnit ins uses des Abschnitts der Zeile ALine, wenn sie noch fehlt.</summary>
function AddUses(const AText: string; ATree: TSyntaxTree; ALine: Integer; const AUnit: string;
  out AEdits: TArray<TTextEdit>): Boolean;
var
  mEdit: TTextEdit;
begin
  AEdits := nil;
  Result := (ATree <> nil) and (AUnit <> '') and
    not TPascalUses.IsUsed(TPascalUses.UsedUnits(ATree.Tokens), AUnit, nil) and
    TPascalUsesEdits.AddUnit(ATree.Tokens, TLineTable.Build(AText).LineStart(ALine), AUnit, TTextLines.LineBreakOf(AText),
    mEdit);
  if Result then
  begin
    AEdits := [mEdit];
  end;
end;

/// <summary>Index des ersten Tokens der Zeile ALine; -1 ohne.</summary>
function FirstTokenOf(const ATokens: TArray<TPascalToken>; ALine: Integer): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATokens) do
  begin
    if ATokens[mIndex].StartPos.Line = ALine then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

/// <summary>Endet vor dem Token AIndex eine Anweisung (";" oder begin), sodass dort eine neue beginnen darf? Nach then,
/// else oder do würde aus einer Anweisung zwei. Kommentare zählen nicht; nach einer Direktive ist es offen.</summary>
function StatementMayStart(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AIndex - 1;
  while (mIndex >= 0) and (ATokens[mIndex].Kind = TPascalTokenKind.Comment) do
  begin
    Dec(mIndex);
  end;
  Result := (mIndex >= 0) and (ATokens[mIndex].IsSymbol(';') or ATokens[mIndex].IsKeyword('begin'));
end;

/// <summary>Endet die Zeile von Exit (Token AExit) mit dessen schließender Klammer und dem ";"?</summary>
function ExitEndsLine(const ATokens: TArray<TPascalToken>; AExit: Integer): Boolean;
var
  mIndex, mDepth: Integer;
begin
  Result := False;
  mDepth := 0;
  for mIndex := AExit + 1 to High(ATokens) do
  begin
    if ATokens[mIndex].StartPos.Line <> ATokens[AExit].StartPos.Line then
    begin
      Exit;
    end;
    if ATokens[mIndex].IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mIndex].IsSymbol(')') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit((mIndex < High(ATokens)) and ATokens[mIndex + 1].IsSymbol(';') and ((mIndex + 1 = High(ATokens)) or
          (ATokens[mIndex + 2].StartPos.Line <> ATokens[AExit].StartPos.Line)));
      end;
    end;
  end;
end;

/// <summary>Zeile "Exit([...]);" allein: "Result := [...];" und "Exit;" darunter.</summary>
function SplitExit(const AText: string; ALine: Integer; out AEdits: TArray<TTextEdit>): Boolean;
var
  mLines: TArray<string>;
  mTokens: TArray<TPascalToken>;
  mLineBreak, mTrimmed, mIndent, mValue: string;
  mExit: Integer;
begin
  AEdits := nil;
  mLines := TTextLines.SplitLines(AText, mLineBreak);
  Result := False;
  if (ALine < 0) or (ALine > High(mLines)) then
  begin
    Exit;
  end;
  mTrimmed := Trim(mLines[ALine]);
  mValue := Copy(mTrimmed, Length(cExitArray), Length(mTrimmed) - Length(cExitArray) - 1);
  if not StartsText(cExitArray, mTrimmed) or not EndsStr(']', mValue) or not EndsStr(');', mTrimmed) then
  begin
    Exit;
  end;
  mTokens := TPascalLexer.Tokenize(AText);
  mExit := FirstTokenOf(mTokens, ALine);
  if (mExit < 0) or not ExitEndsLine(mTokens, mExit) or not StatementMayStart(mTokens, mExit) then
  begin
    Exit;
  end;
  mIndent := TTextLines.IndentOf(mLines[ALine]);
  AEdits := [TTextEdit.Create(TTextRange.Create(ALine, 0, ALine, Length(mLines[ALine])),
    mIndent + 'Result := ' + mValue + ';' + mLineBreak + mIndent + 'Exit;')];
  Result := True;
end;

{ TCompilerPitfallFixes }

class function TCompilerPitfallFixes.Edits(APitfall: TCompilerPitfall; const AText: string; ATree: TSyntaxTree;
  ALine: Integer; out AEdits: TArray<TTextEdit>): Boolean;
var
  mInfo: TCompilerPitfallInfo;
begin
  AEdits := nil;
  Result := False;
  if ALine < 0 then
  begin
    Exit;
  end;
  mInfo := TCompilerPitfalls.Info(APitfall, TAtlasLocale.Language);
  case mInfo.FixKind of
    TPitfallFix.QualifySystemMonitor:
      Result := QualifyMonitor(TTextLines.LineAt(TTextLines.SplitLines(AText), ALine), ALine, AEdits);
    TPitfallFix.AddUses:
      Result := AddUses(AText, ATree, ALine, mInfo.UsesUnit, AEdits);
    TPitfallFix.ExitArrayLiteral:
      Result := SplitExit(AText, ALine, AEdits);
    TPitfallFix.None:
      Result := False;
  end;
end;

end.
