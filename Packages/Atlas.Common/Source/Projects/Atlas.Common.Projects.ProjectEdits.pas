unit Atlas.Common.Projects.ProjectEdits;

// Einträge in Projektdateien als Textänderungen (#274, #297, #299, #3123): Unit in die uses-Liste einer .dpr
// bzw. die contains-Liste einer .dpk, DCCReference in die .dproj. Reine Textfunktionen für Editing (neue Units)
// und Prüfregeln (Schnellkorrektur von project-unit-not-listed).

interface

uses
  Atlas.Common.Documents.Contract;

type
  TProjectEdits = record
    /// <summary>Edit für die .dpr: "AUnitName in 'AFileName'" am Ende des uses, ohne Formular (#274); in einer
    /// .dpk am Ende von contains (#299). False ohne Liste oder wenn die Unit dort schon steht.</summary>
    class function UnitProgramEdit(const AText, AUnitName, AFileName: string; out AEdit: TTextEdit): Boolean; static;
    /// <summary>Edit für die .dproj: DCCReference Include="AFileName" hinter dem letzten DCCReference, mit
    /// AChildren als Unterelemente (z. B. "&lt;Form&gt;Haupt&lt;/Form&gt;"), eine Stufe tiefer eingerückt; ohne
    /// DCCReference ohne Unterelemente vor der ersten BuildConfiguration (#297). False ohne beides.</summary>
    class function ReferenceEdit(const AText, AFileName: string; const AChildren: TArray<string>;
      out AEdit: TTextEdit): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Text.Lines;

function IsWordToken(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.Kind in [TPascalTokenKind.Identifier, TPascalTokenKind.Keyword];
end;

/// <summary>Index des ersten Worts AWord; -1 ohne.</summary>
function WordIndex(const ATokens: TArray<TPascalToken>; const AWord: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ATokens) do
  begin
    if IsWordToken(ATokens[mIndex]) and SameText(ATokens[mIndex].Text, AWord) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Semikolon der Liste, deren Schlüsselwort an AList steht; -1, wenn die Liste AUnitName schon nennt
/// oder nicht endet. Namen bis "in", "," oder ";" zusammensetzen; Pfade und Kommentare zählen nicht.</summary>
function ListSemicolon(const ATokens: TArray<TPascalToken>; AList: Integer; const AUnitName: string): Integer;
var
  mNext: Integer;
  mName: string;
  mInName: Boolean;
begin
  Result := -1;
  mName := '';
  mInName := True;
  for mNext := AList + 1 to High(ATokens) do
  begin
    if ATokens[mNext].IsSymbol(';') or ATokens[mNext].IsSymbol(',') then
    begin
      if SameText(mName, AUnitName) then
      begin
        Exit(-1);
      end;
      mName := '';
      mInName := True;
      if ATokens[mNext].IsSymbol(';') then
      begin
        Exit(mNext);
      end;
    end
    else if ATokens[mNext].IsKeyword('in') then
    begin
      mInName := False;
    end
    else if mInName and (IsWordToken(ATokens[mNext]) or ATokens[mNext].IsSymbol('.')) then
    begin
      mName := mName + ATokens[mNext].Text;
    end;
  end;
end;

class function TProjectEdits.UnitProgramEdit(const AText, AUnitName, AFileName: string;
  out AEdit: TTextEdit): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mList, mSemicolon: Integer;
begin
  AEdit := Default(TTextEdit);
  mTokens := TPascalLexer.Tokenize(AText);
  // Packages führen ihre Units unter contains, Programme unter uses.
  mList := WordIndex(mTokens, 'contains');
  if mList < 0 then
  begin
    mList := WordIndex(mTokens, 'uses');
  end;
  mSemicolon := -1;
  if mList >= 0 then
  begin
    mSemicolon := ListSemicolon(mTokens, mList, AUnitName);
  end;
  Result := mSemicolon >= 0;
  if Result then
  begin
    AEdit := TTextEdit.Create(TTextRange.Create(mTokens[mSemicolon].StartPos, mTokens[mSemicolon].StartPos),
      Format(',%s  %s in %s', [TTextLines.LineBreakOf(AText), AUnitName, QuotedStr(AFileName)]));
  end;
end;

/// <summary>Letzte Zeile des letzten DCCReference (mehrzeilig bis zum schließenden Tag); -1 ohne.</summary>
function LastReferenceLine(const ALines: TArray<string>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ALines) do
  begin
    if Pos('<DCCReference ', ALines[mIndex]) > 0 then
    begin
      Result := mIndex;
      while (Result < High(ALines)) and not EndsText('/>', TrimRight(ALines[Result])) and
        (Pos('</DCCReference>', ALines[Result]) = 0) do
      begin
        Inc(Result);
      end;
    end;
  end;
end;

/// <summary>Projekt ohne Units (Konsolenprogramm): Eintrag vor die erste BuildConfiguration im selben
/// ItemGroup; False ohne.</summary>
function FirstReferenceEdit(const ALines: TArray<string>; const AFileName, ALineBreak: string;
  out AEdit: TTextEdit): Boolean;
var
  mIndex: Integer;
  mIndent: string;
begin
  Result := False;
  AEdit := Default(TTextEdit);
  for mIndex := 0 to High(ALines) do
  begin
    if Pos('<BuildConfiguration ', ALines[mIndex]) > 0 then
    begin
      mIndent := Copy(ALines[mIndex], 1, Pos('<', ALines[mIndex]) - 1);
      AEdit := TTextEdit.Create(TTextRange.Create(mIndex, 0, mIndex, 0),
        Format('%s<DCCReference Include="%s"/>', [mIndent, AFileName]) + ALineBreak);
      Exit(True);
    end;
  end;
end;

class function TProjectEdits.ReferenceEdit(const AText, AFileName: string; const AChildren: TArray<string>;
  out AEdit: TTextEdit): Boolean;
var
  mLines: TArray<string>;
  mLast: Integer;
  mIndent, mLB, mText, mChild: string;
begin
  mLB := TTextLines.LineBreakOf(AText);
  mLines := AText.Split([mLB]);
  mLast := LastReferenceLine(mLines);
  if mLast < 0 then
  begin
    Exit(FirstReferenceEdit(mLines, AFileName, mLB, AEdit));
  end;
  mIndent := Copy(mLines[mLast], 1, Pos('<', mLines[mLast]) - 1);
  if AChildren = nil then
  begin
    mText := Format('%s<DCCReference Include="%s"/>', [mIndent, AFileName]);
  end
  else
  begin
    mText := Format('%s<DCCReference Include="%s">', [mIndent, AFileName]);
    for mChild in AChildren do
    begin
      mText := mText + mLB + mIndent + '    ' + mChild;
    end;
    mText := mText + mLB + mIndent + '</DCCReference>';
  end;
  AEdit := TTextEdit.Create(TTextRange.Create(mLast, Length(mLines[mLast]), mLast, Length(mLines[mLast])), mLB + mText);
  Result := True;
end;

end.
