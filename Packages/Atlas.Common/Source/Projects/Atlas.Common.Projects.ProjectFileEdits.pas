/// <summary>Bildet Einträge in .dpr/.dpk und .dproj als Text-Edits (#274, #297, #3125), ohne den übrigen Text zu
/// ändern.</summary>
/// <remarks>
/// Einträge in .dpr/.dpk und .dproj als Text-Edits (#274, #297, #3125): eine Unit
/// ans Ende von uses bzw. contains, ein DCCReference hinter den letzten oder an
/// Stelle eines vorhandenen. Der übrige Text bleibt unverändert. Genutzt beim
/// Anlegen von Units (Editing) und von den Korrekturen der Projektregeln.</remarks>
unit Atlas.Common.Projects.ProjectFileEdits;

interface

uses
  Atlas.Common.Documents.Contract;

type
  TProjectFileEdits = class
  public
    /// <summary>Edit für die .dpr: "AUnitName in 'AFileName'" am Ende des uses, mit AComment ('' = ohne, sonst
    /// z. B. {frmKunde}); in einer .dpk am Ende von contains. False ohne Liste oder wenn die Unit dort schon steht.
    /// </summary>
    class function UsesEntryEdit(const AText, AUnitName, AFileName, AComment: string; out AEdit: TTextEdit): Boolean;
      static;
    /// <summary>Text eines DCCReference ohne Einrückung: ohne AForm einzeilig, sonst mit Form und bei ADesignClass
    /// (TFrame, TDataModule; '' = Formular) mit FormType dfm und DesignClass, Zeilen getrennt durch ALineBreak und
    /// AIndent.</summary>
    class function ReferenceText(const AFileName, AForm, ADesignClass, AIndent, ALineBreak: string): string; static;
    /// <summary>Edit für die .dproj: DCCReference hinter dem letzten DCCReference, ohne solche vor der ersten
    /// BuildConfiguration. False ohne beides.</summary>
    class function ReferenceEdit(const AText, AFileName, AForm, ADesignClass: string; out AEdit: TTextEdit): Boolean;
      static;
    /// <summary>Edit für die .dproj: ersetzt das DCCReference, das in Zeile ALine (ab 0) beginnt, bis zu seinem
    /// Ende. False, wenn dort keines beginnt.</summary>
    class function ReplaceReferenceEdit(const AText: string; ALine: Integer; const AFileName, AForm,
      ADesignClass: string; out AEdit: TTextEdit): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Projects.Internals.Xml,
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

/// <summary>Beginnt der Quelltext mit "package"? Nur dann leitet "contains" die Liste der Units ein.</summary>
function IsPackage(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
begin
  for mToken in ATokens do
  begin
    if IsWordToken(mToken) then
    begin
      Exit(SameText(mToken.Text, 'package'));
    end;
  end;
  Result := False;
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

class function TProjectFileEdits.UsesEntryEdit(const AText, AUnitName, AFileName, AComment: string;
  out AEdit: TTextEdit): Boolean;
var
  mTokens: TArray<TPascalToken>;
  mList, mSemicolon: Integer;
  mEntry: string;
begin
  AEdit := Default(TTextEdit);
  mTokens := TPascalLexer.Tokenize(AText);
  // Packages führen ihre Units unter contains, Programme unter uses.
  if IsPackage(mTokens) then
  begin
    mList := WordIndex(mTokens, 'contains');
  end
  else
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
    mEntry := Format(',%s  %s in %s', [TTextLines.LineBreakOf(AText), AUnitName, QuotedStr(AFileName)]);
    if AComment <> '' then
    begin
      mEntry := mEntry + ' ' + AComment;
    end;
    AEdit := TTextEdit.Create(TTextRange.Create(mTokens[mSemicolon].StartPos, mTokens[mSemicolon].StartPos), mEntry);
  end;
end;

class function TProjectFileEdits.ReferenceText(const AFileName, AForm, ADesignClass, AIndent,
  ALineBreak: string): string;
begin
  if AForm = '' then
  begin
    Exit(Format('<DCCReference Include="%s"/>', [TXmlValues.Escape(AFileName)]));
  end;
  Result := Format('<DCCReference Include="%s">', [TXmlValues.Escape(AFileName)]) + ALineBreak +
    Format('%s    <Form>%s</Form>', [AIndent, TXmlValues.Escape(AForm)]);
  if ADesignClass <> '' then
  begin
    Result := Result + ALineBreak + Format('%s    <FormType>dfm</FormType>', [AIndent]) + ALineBreak +
      Format('%s    <DesignClass>%s</DesignClass>', [AIndent, TXmlValues.Escape(ADesignClass)]);
  end;
  Result := Result + ALineBreak + AIndent + '</DCCReference>';
end;

/// <summary>Letzte Zeile des DCCReference, das in AFirst beginnt (mehrzeilig bis zum schließenden Tag).</summary>
function ReferenceEnd(const ALines: TArray<string>; AFirst: Integer): Integer;
begin
  Result := AFirst;
  while (Result < High(ALines)) and not EndsText('/>', TrimRight(ALines[Result])) and
    (Pos('</DCCReference>', ALines[Result]) = 0) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Letzte Zeile des letzten DCCReference; -1 ohne.</summary>
function LastReferenceLine(const ALines: TArray<string>): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(ALines) do
  begin
    if Pos('<DCCReference ', ALines[mIndex]) > 0 then
    begin
      Result := ReferenceEnd(ALines, mIndex);
    end;
  end;
end;

/// <summary>Projekt ohne Units (Konsolenprogramm): Eintrag vor die erste BuildConfiguration im selben
/// ItemGroup; False ohne.</summary>
function FirstReferenceEdit(const ALines: TArray<string>; const AFileName, AForm, ADesignClass, ALineBreak: string;
  out AEdit: TTextEdit): Boolean;
var
  mIndex: Integer;
  mIndent: string;
begin
  Result := False;
  for mIndex := 0 to High(ALines) do
  begin
    if Pos('<BuildConfiguration ', ALines[mIndex]) > 0 then
    begin
      mIndent := TTextLines.IndentOf(ALines[mIndex]);
      AEdit := TTextEdit.Create(TTextRange.Create(mIndex, 0, mIndex, 0), mIndent +
        TProjectFileEdits.ReferenceText(AFileName, AForm, ADesignClass, mIndent, ALineBreak) + ALineBreak);
      Exit(True);
    end;
  end;
end;

class function TProjectFileEdits.ReferenceEdit(const AText, AFileName, AForm, ADesignClass: string;
  out AEdit: TTextEdit): Boolean;
var
  mLines: TArray<string>;
  mLast: Integer;
  mIndent, mLineBreak: string;
begin
  mLineBreak := TTextLines.LineBreakOf(AText);
  mLines := AText.Split([mLineBreak]);
  mLast := LastReferenceLine(mLines);
  if mLast < 0 then
  begin
    Exit(FirstReferenceEdit(mLines, AFileName, AForm, ADesignClass, mLineBreak, AEdit));
  end;
  mIndent := TTextLines.IndentOf(mLines[mLast]);
  AEdit := TTextEdit.Create(TTextRange.Create(mLast, Length(mLines[mLast]), mLast, Length(mLines[mLast])),
    mLineBreak + mIndent + ReferenceText(AFileName, AForm, ADesignClass, mIndent, mLineBreak));
  Result := True;
end;

class function TProjectFileEdits.ReplaceReferenceEdit(const AText: string; ALine: Integer; const AFileName, AForm,
  ADesignClass: string; out AEdit: TTextEdit): Boolean;
var
  mLines: TArray<string>;
  mLast, mStart: Integer;
  mIndent, mLineBreak: string;
begin
  AEdit := Default(TTextEdit);
  mLineBreak := TTextLines.LineBreakOf(AText);
  mLines := AText.Split([mLineBreak]);
  Result := (ALine >= 0) and (ALine <= High(mLines)) and (Pos('<DCCReference ', mLines[ALine]) > 0);
  if not Result then
  begin
    Exit;
  end;
  mLast := ReferenceEnd(mLines, ALine);
  mStart := Pos('<DCCReference ', mLines[ALine]) - 1;
  mIndent := TTextLines.IndentOf(mLines[ALine]);
  AEdit := TTextEdit.Create(TTextRange.Create(ALine, mStart, mLast, Length(mLines[mLast])),
    ReferenceText(AFileName, AForm, ADesignClass, mIndent, mLineBreak));
end;

end.
