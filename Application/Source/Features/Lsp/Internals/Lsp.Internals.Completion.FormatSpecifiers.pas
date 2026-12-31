/// <summary>Platzhalter in Format-Strings (#2579): nach "%" im Formatstring einer Formatroutine passende Platzhalter
/// (%d, %s, %.2f …) zum Typ des Arguments.</summary>
/// <remarks>
/// Platzhalter in Format-Strings (#2579): Nach "%" im Formatstring einer Formatroutine (Format, FmtStr, eigene aus
/// formatFunctions/formatMethods, Atlas.Common.Pascal.FormatRoutines) schlägt die Vervollständigung Platzhalter
/// passend zum Typ des zugehörigen Arguments vor. Teil der Vervollständigung (Lsp.Adapters.Completion).
/// - Die Stelle erkennt TFormatSpecifierSites.SiteAt (Atlas.Text.FormatSpecifiers) an der Zeile: Cursor im
///   String-Literal hinter "%" und dem bisher Getippten
///   (Index, "-", Breite, Genauigkeit). "%%" ist ein Prozentzeichen und bekommt nichts.
/// - Ob der Aufruf eine Formatroutine ist und welche Argumente in [...] stehen, liefert der Parameter-Hint
///   (Lsp.Adapters.SignatureHelp, Lsp.Internals.SignatureHelp). Fehlt das schließende Hochkomma noch, gilt der Text
///   mit einem Hochkomma am Cursor.
/// - Welches Argument der Platzhalter bekommt, zählt Atlas.Common.Pascal.FormatStrings wie FormatBuf ("%0:s", "*")
///   über den Text des Literals vor dem "%". Verkettete Literale ('a' + 'b') zählen nur ab dem Literal am Cursor.
/// - Die Typtabelle (Integer, Double, string …) teilen sich Vervollständigung, Parameter-Hint und format-args
///   (TFormatString.NamedClass, TFormatString.Fits).
/// - Steht das Argument noch nicht da (oder ist sein Typ unbekannt), kommen alle Platzhalter; ProjectUses zählt,
///   wie oft der Platzhalter im Dokument schon steht. Die Beispielausgabe setzt das Plugin (Formateinstellungen des
///   Systems); der Eintrag trägt dafür Action "format" und den Typ des Arguments als Detail.</remarks>
unit Lsp.Internals.Completion.FormatSpecifiers;

interface

uses
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Pascal.FormatRoutines,
  Atlas.Common.Pascal.FormatStrings;

type
  TCompletionFormatSpecifiers = class
  public
    const
      /// <summary>Action der Einträge: Das Plugin setzt die Beispielausgabe.</summary>
      cAction = 'format';
    /// <summary>Argument (ab 0), das ein Platzhalter "%" + ATyped hinter APrefix bekommt; -1, wenn die Zuordnung
    /// unbekannt ist (Index "*").</summary>
    class function NextArgument(const APrefix, ATyped: string): Integer; static;
    /// <summary>Vorgeschlagene Platzhalter für ein Argument der Art AClass, gebräuchliche zuerst; alle bei
    /// unbekannter Art.</summary>
    class function Candidates(AClass: TFormatArgumentClass): TArray<string>; static;
    /// <summary>Platzhalter am Cursor von ARequest für die Formatroutinen ARoutines (leer: die eingebauten); False,
    /// wenn der Cursor nicht hinter einem "%" im Formatstring einer Formatroutine steht.</summary>
    class function Items(ARequest: TCompletionRequest; const ARoutines: TArray<TFormatRoutine>;
      out AItems: TCompletionItems): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.FormatSpecifiers,
  Lsp.Internals.SignatureHelp;

const
  /// <summary>Alle Vorschläge, gebräuchliche zuerst; Candidates filtert nach TFormatString.Fits.</summary>
  cSpecifiers: array[0..11] of string = ('%s', '%d', '%.2f', '%n', '%x', '%5d', '%.3d', '%f', '%e', '%m', '%-20s',
    '%p');
  cQuote = '''';


class function TCompletionFormatSpecifiers.NextArgument(const APrefix, ATyped: string): Integer;
var
  mFormat: TFormatString;
  mSpec: TFormatSpec;
begin
  mFormat := TFormatString.Parse(APrefix + '%' + ATyped + 's');
  Result := -1;
  if Length(mFormat.Specs) = 0 then
  begin
    Exit;
  end;
  mSpec := mFormat.Specs[High(mFormat.Specs)];
  if not mSpec.Dynamic then
  begin
    Result := mSpec.Argument;
  end;
end;

class function TCompletionFormatSpecifiers.Candidates(AClass: TFormatArgumentClass): TArray<string>;
var
  mSpecifier: string;
begin
  Result := nil;
  for mSpecifier in cSpecifiers do
  begin
    if TFormatString.Fits(mSpecifier[Length(mSpecifier)], AClass) then
    begin
      Result := Result + [mSpecifier];
    end;
  end;
end;

/// <summary>Erstes und letztes Token in ARange; False ohne.</summary>
function TokensIn(ATree: TSyntaxTree; const ARange: TTextRange; out AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  AFirst := -1;
  ALast := -1;
  for mIndex := 0 to High(ATree.Tokens) do
  begin
    // Contains schließt das Ende aus; das letzte Token endet genau dort.
    if ARange.Contains(ATree.Tokens[mIndex].StartPos) and
      (TTextPosition.Compare(ATree.Tokens[mIndex].EndPos, ARange.EndPos) <= 0) then
    begin
      if AFirst < 0 then
      begin
        AFirst := mIndex;
      end;
      ALast := mIndex;
    end;
  end;
  Result := AFirst >= 0;
end;

/// <summary>Stelle hinter dem "[" der Argumentliste im selben Aufruf hinter APosition; False, wenn der Aufruf
/// vorher endet.</summary>
function ListPosition(ATree: TSyntaxTree; const APosition: TTextPosition; out AListPosition: TTextPosition): Boolean;
var
  mIndex, mDepth: Integer;
begin
  mDepth := 0;
  for mIndex := 0 to High(ATree.Tokens) do
  begin
    if TTextPosition.Compare(ATree.Tokens[mIndex].StartPos, APosition) < 0 then
    begin
      Continue;
    end;
    if (mDepth = 0) and ATree.Tokens[mIndex].IsSymbol('[') then
    begin
      AListPosition := ATree.Tokens[mIndex].EndPos;
      Exit(True);
    end;
    if ATree.Tokens[mIndex].IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if ATree.Tokens[mIndex].IsSymbol(')') then
    begin
      Dec(mDepth);
    end;
    if (mDepth < 0) or ATree.Tokens[mIndex].IsSymbol(';') then
    begin
      Break;
    end;
  end;
  Result := False;
end;

/// <summary>Parameterhilfe an APosition mit den Formatroutinen ARoutines (leer: die eingebauten).</summary>
function HelpAt(ARequest: TCompletionRequest; ATree: TSyntaxTree; const AText: string;
  const ARoutines: TArray<TFormatRoutine>; const APosition: TTextPosition): TSignatureHelp;
var
  mHelpRequest: TSignatureHelpRequest;
begin
  mHelpRequest := TSignatureHelpRequest.Create(ARequest.Resolver, ARequest.Index, ATree, AText, ARequest.FileName,
    ARequest.ReadText);
  mHelpRequest.FormatAtCursor := True;
  if Length(ARoutines) > 0 then
  begin
    mHelpRequest.Routines := ARoutines;
  end;
  Result := TSignatureHelps.HelpAt(mHelpRequest, APosition);
end;

/// <summary>Typname des Arguments AArgument im Aufruf am Cursor; '' ohne Argument oder ohne bekannten Typ. False,
/// wenn der Cursor nicht im Formatstring einer Formatroutine steht. Die Argumente (und bei eigenen Routinen ohne
/// feste Stelle den Formatstring) findet der Parameter-Hint erst in der Liste: Davor kennt er nur die Argumente bis
/// zum Cursor.</summary>
function ArgumentTypeAt(ARequest: TCompletionRequest; ATree: TSyntaxTree; const AText: string;
  const ARoutines: TArray<TFormatRoutine>; AArgument: Integer; out ATypeName: string): Boolean;
var
  mHelp: TSignatureHelp;
  mList: TTextPosition;
  mActive, mFirst, mLast: Integer;
begin
  ATypeName := '';
  mHelp := HelpAt(ARequest, ATree, AText, ARoutines, ARequest.Position);
  mActive := mHelp.ActiveParameter;
  if mHelp.Found and ListPosition(ATree, ARequest.Position, mList) then
  begin
    mHelp := HelpAt(ARequest, ATree, AText, ARoutines, mList);
  end;
  Result := mHelp.Format.Found and (mActive = mHelp.Format.FormatParameter);
  if Result and (AArgument >= 0) and (AArgument <= High(mHelp.Format.Arguments)) and
    TokensIn(ATree, mHelp.Format.Arguments[AArgument], mFirst, mLast) then
  begin
    ATypeName := TSignatureHelps.ArgumentType(ARequest.Resolver, ATree, ARequest.FileName, mFirst, mLast);
  end;
end;

/// <summary>Text von ARequest mit einem Hochkomma am Cursor (offenes Literal beim Tippen).</summary>
function ClosedText(ARequest: TCompletionRequest): string;
var
  mOffset: Integer;
begin
  mOffset := ARequest.OffsetAt(ARequest.Position);
  Result := Copy(ARequest.Text, 1, mOffset) + cQuote + Copy(ARequest.Text, mOffset + 1, MaxInt);
end;

/// <summary>Wie oft AText den Platzhalter ASpecifier enthält.</summary>
function Occurrences(const AText, ASpecifier: string): Integer;
var
  mFrom: Integer;
begin
  Result := 0;
  mFrom := Pos(ASpecifier, AText);
  while mFrom > 0 do
  begin
    Inc(Result);
    mFrom := Pos(ASpecifier, AText, mFrom + Length(ASpecifier));
  end;
end;

/// <summary>Eintrag für ASpecifier: ersetzt "%" und das Getippte.</summary>
function SpecifierItem(ARequest: TCompletionRequest; const ASite: TFormatSpecifierSite; const ASpecifier,
  ATypeName: string): TCompletionItem;
begin
  Result := Default(TCompletionItem);
  Result.Name := ASpecifier;
  Result.FilterText := ASpecifier;
  Result.Detail := ATypeName;
  Result.Kind := cKindConstant;
  Result.Action := TCompletionFormatSpecifiers.cAction;
  Result.HasTextEdit := True;
  Result.TextEdit := TTextEdit.Create(TTextRange.Create(ARequest.Position.Line, ASite.Percent, ARequest.Position.Line,
    ARequest.Position.Character), ASpecifier);
  // Ohne bekannten Typ ordnet die Häufigkeit im Dokument.
  if ATypeName = '' then
  begin
    Result.ProjectUses := Occurrences(ARequest.Text, ASpecifier);
  end;
end;

/// <summary>Typ des Arguments zum Platzhalter ASite; False außerhalb des Formatstrings einer Formatroutine.</summary>
function SiteType(ARequest: TCompletionRequest; const ASite: TFormatSpecifierSite;
  const ARoutines: TArray<TFormatRoutine>; out ATypeName: string): Boolean;
var
  mTree: TSyntaxTree;
  mText: string;
begin
  if ASite.Closed then
  begin
    Exit(ArgumentTypeAt(ARequest, ARequest.Tree, ARequest.Text, ARoutines,
      TCompletionFormatSpecifiers.NextArgument(ASite.Prefix, ASite.Typed), ATypeName));
  end;
  mText := ClosedText(ARequest);
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    Result := ArgumentTypeAt(ARequest, mTree, mText, ARoutines,
      TCompletionFormatSpecifiers.NextArgument(ASite.Prefix, ASite.Typed), ATypeName);
  finally
    mTree.Free;
  end;
end;

class function TCompletionFormatSpecifiers.Items(ARequest: TCompletionRequest;
  const ARoutines: TArray<TFormatRoutine>; out AItems: TCompletionItems): Boolean;
var
  mSite: TFormatSpecifierSite;
  mTypeName, mSpecifier: string;
begin
  AItems := Default(TCompletionItems);
  Result := (ARequest.Tree <> nil) and TFormatSpecifierSites.SiteAt(ARequest.LineText(ARequest.Position.Line), ARequest.Position.Character,
    mSite) and SiteType(ARequest, mSite, ARoutines, mTypeName);
  if not Result then
  begin
    Exit;
  end;
  for mSpecifier in Candidates(TFormatString.NamedClass(mTypeName)) do
  begin
    AItems.Items := AItems.Items + [SpecifierItem(ARequest, mSite, mSpecifier, mTypeName)];
  end;
end;

end.
