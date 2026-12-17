/// <summary>Ergänzt uses-Listen und schreibt sie neu (doppelte entfernen, sortieren, gruppieren).</summary>
/// <remarks>
/// uses-Listen ergänzen und umschreiben (#180), ohne Protokollbezug; gelesen werden sie mit
/// TPascalUses (Atlas.Common.Pascal.UsesClauses).
///
/// - Rewrite (#284) schreibt die schlichten Listen neu: doppelte entfernen,
///   sortieren (alphabetisch, nach Namespace gruppiert oder nach Herkunft
///   gegliedert, #2794), Namen streichen. Listen mit Direktiven ({$IFDEF})
///   bleiben unberührt.
/// - Kommentare in der Liste: Eine Kommentarzeile beginnt einen Abschnitt
///   (// Formulare); sortiert wird nur innerhalb der Abschnitte, die
///   Kommentarzeilen bleiben stehen. Ein Kommentar hinter einem Eintrag (in
///   derselben Zeile) wandert mit dem Eintrag. Ohne Sortieren bleibt die
///   Zeilenaufteilung, nur gestrichene Einträge entfallen.
/// - Nach Herkunft: je Gruppe (TUsesGroups) eine eigene Zeile, bei Bedarf
///   umbrochen, mit Gruppenkommentar { System } darüber, sobald es mehr als
///   eine Gruppe gibt. Alte Gruppenkommentare entfallen, andere Kommentare vor
///   dem ersten Eintrag bleiben.
/// - Gleichnamige Deklarationen (#3445): Delphi sucht einen Bezeichner ohne
///   Punkt davor in den uses-Einträgen von hinten nach vorn, die zuletzt
///   genannte Unit gewinnt (DeleteFile aus System.SysUtils hinter
///   Winapi.Windows). Mit TUsesRewrite.DeclaredOf bleibt beim Sortieren jede
///   Unit, die einen in der Datei so genannten Namen liefert, hinter den
///   anderen Einträgen ihrer Liste, die ihn auch deklarieren. Sonst wird wie
///   gewohnt sortiert; nach Herkunft kann eine Gruppe dafür zweimal erscheinen.
///
/// - Abschnitt: in einer Unit interface oder implementation, je nachdem, wo der
///   Cursor steht; in Programmen und Packages die uses nach dem Kopf.
/// - Gibt es dort schon ein uses, kommt der Name vor dessen Semikolon, hinter den
///   letzten Eintrag in dessen Zeile. Eine eigene Zeile mit gleicher Einrückung
///   bekommt er nur, wenn die mehrzeilige Liste einen Eintrag je Zeile führt
///   oder die letzte Zeile sonst zu lang würde.
///   Sonst entsteht hinter dem Abschnittswort ein neues uses.
/// - Eine Unit gilt als eingebunden, wenn sie in einem der beiden uses steht,
///   auch ohne Namespace-Präfix (SysUtils für System.SysUtils, wenn "System"
///   zu den Namespaces des Projekts gehört).</remarks>
unit Atlas.Common.Pascal.UsesEdits;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract;

type
  TPascalUsesEdits = class
  public
    /// <summary>Bezeichner ohne Punkt davor (klein geschrieben) in den Token AFirst bis ALast, außerhalb der
    /// uses-Listen (#3445, #3447). Der Aufrufer gibt das Ergebnis frei.</summary>
    class function NamesWithoutDot(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer):
      TDictionary<string, Boolean>; static;
    /// <summary>Schreibt die schlichten Listen nach AOptions um; False ohne Änderung.</summary>
    class function Rewrite(const ATokens: TArray<TPascalToken>; const AText: string; const AOptions: TUsesRewrite;
      const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean; static;
    /// <summary>Edit, das AUnitName in das uses des Abschnitts an AOffset einträgt;
    /// False, wenn kein passender Abschnitt gefunden wird.</summary>
    class function AddUnit(const ATokens: TArray<TPascalToken>; AOffset: Integer; const AUnitName: string;
      const ALineBreak: string; out AEdit: TTextEdit): Boolean; static;
    /// <summary>Wie AddUnit, aber False, wenn AUnitName schon eingebunden ist (auch über ANamespaces oder ohne
    /// Namespace).</summary>
    class function AddMissingUnit(const ATokens: TArray<TPascalToken>; AOffset: Integer; const AUnitName: string;
      const ANamespaces: TArray<string>; const ALineBreak: string; out AEdit: TTextEdit): Boolean; static;
    /// <summary>Räumt die uses-Listen auf (#182): doppelte Einträge entfernen, auch solche im
    /// implementation-uses, die schon im interface stehen; mit ASort alphabetisch sortieren.
    /// Listen mit Direktiven oder //-Kommentaren bleiben unangetastet. False ohne Änderung.</summary>
    class function Organize(const ATokens: TArray<TPascalToken>; const AText: string; ASort: Boolean;
      const ALineBreak: string; out AEdits: TArray<TTextEdit>; AByNamespace: Boolean): Boolean; overload; static;
    /// <summary>Wie oben mit AByNamespace = False.</summary>
    class function Organize(const ATokens: TArray<TPascalToken>; const AText: string; ASort: Boolean;
      const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean; overload; static;
  end;

implementation

uses
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.UsesGroups,
  System.Math,
  System.StrUtils;

type
  TUsesItem = record
    Name: string;
    Text: string;
    Order: Integer;
    /// <summary>Nur beim Gliedern nach Herkunft gesetzt.</summary>
    Group: TUsesGroup;
    /// <summary>Kommentar hinter dem Eintrag in derselben Zeile (nur in Listen mit Abschnitten).</summary>
    Comment: string;
    /// <summary>Zeile des Eintrags im Quelltext (nur in Listen mit Abschnitten).</summary>
    Line: Integer;
  end;

  /// <summary>Abschnitt einer uses-Liste: Kommentarzeilen darüber und die Einträge bis zum nächsten.</summary>
  TUsesSection = record
    Heading: TArray<string>;
    Items: TArray<TUsesItem>;
  end;

  /// <summary>[I][J]: Der Eintrag I muss vor dem Eintrag J bleiben (#3445); nil = keine Bindung.</summary>
  TUsesPrecedence = TArray<TArray<Boolean>>;

function TokenEnd(const AToken: TPascalToken): Integer;
begin
  Result := AToken.Offset + Length(AToken.Text);
end;

/// <summary>Sortierschlüssel der Gruppe: Namespace, Units ohne Namespace zuletzt.</summary>
function GroupOf(const AName: string): string;
var
  mDot: Integer;
begin
  mDot := Pos('.', AName);
  if mDot = 0 then
  begin
    Result := #$FFFF;
  end
  else
  begin
    Result := Copy(AName, 1, mDot - 1);
  end;
end;

/// <summary>Reihenfolge beim Sortieren: mit AGrouped nach Gruppe (#2794), sonst mit AByNamespace nach Namespace,
/// dann nach Name; bei Gleichstand bleibt die bisherige Reihenfolge.</summary>
function ItemLess(const A, B: TUsesItem; AGrouped, AByNamespace: Boolean): Boolean;
var
  mCompared: Integer;
begin
  mCompared := 0;
  if AGrouped then
  begin
    mCompared := Ord(A.Group) - Ord(B.Group);
  end
  else if AByNamespace then
  begin
    mCompared := CompareText(GroupOf(A.Name), GroupOf(B.Name));
  end;
  if mCompared = 0 then
  begin
    mCompared := CompareText(A.Name, B.Name);
  end;
  Result := (mCompared < 0) or ((mCompared = 0) and (A.Order < B.Order));
end;

/// <summary>Darf der Eintrag AIndex als nächster kommen? Ja, wenn kein noch nicht gesetzter Eintrag vor ihm bleiben
/// muss.</summary>
function IsFree(const APrecedence: TUsesPrecedence; const APlaced: TArray<Boolean>; AIndex: Integer): Boolean;
var
  mOther: Integer;
begin
  Result := True;
  if APrecedence = nil then
  begin
    Exit;
  end;
  for mOther := 0 to High(APlaced) do
  begin
    if not APlaced[mOther] and APrecedence[mOther][AIndex] then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Stabil nach ItemLess sortieren; ein Eintrag, der nach APrecedence vor einem anderen bleiben muss, kommt
/// vor diesen (#3445). Gesetzt wird jeweils der kleinste freie Eintrag; uses-Listen sind kurz.</summary>
procedure SortItems(var AItems: TArray<TUsesItem>; const APrecedence: TUsesPrecedence; AGrouped,
  AByNamespace: Boolean);
var
  mPlaced: TArray<Boolean>;
  mSorted: TArray<TUsesItem>;
  mStep, mIndex, mBest: Integer;
begin
  SetLength(mPlaced, Length(AItems));
  SetLength(mSorted, Length(AItems));
  for mStep := 0 to High(AItems) do
  begin
    mBest := -1;
    for mIndex := 0 to High(AItems) do
    begin
      if not mPlaced[mIndex] and IsFree(APrecedence, mPlaced, mIndex) and
        ((mBest < 0) or ItemLess(AItems[mIndex], AItems[mBest], AGrouped, AByNamespace)) then
      begin
        mBest := mIndex;
      end;
    end;
    mPlaced[mBest] := True;
    mSorted[mStep] := AItems[mBest];
  end;
  AItems := mSorted;
end;

/// <summary>Namen (klein), die die Datei außerhalb der uses-Listen ohne Punkt davor nennt (#3445): Nur sie sucht
/// Delphi in den uses-Einträgen.</summary>
class function TPascalUsesEdits.NamesWithoutDot(const ATokens: TArray<TPascalToken>; AFirst, ALast: Integer):
  TDictionary<string, Boolean>;
var
  mClauses: TArray<TUsesClauseInfo>;
  mIndex, mClause: Integer;
  mAfterDot: Boolean;
begin
  Result := TDictionary<string, Boolean>.Create;
  mClauses := TPascalUses.Clauses(ATokens);
  mClause := 0;
  // Listen vor AFirst überspringen.
  while (mClause <= High(mClauses)) and (mClauses[mClause].UsesIndex < AFirst) do
  begin
    Inc(mClause);
  end;
  mAfterDot := False;
  mIndex := Max(AFirst, 0);
  while mIndex <= Min(ALast, High(ATokens)) do
  begin
    if (mClause <= High(mClauses)) and (mIndex = mClauses[mClause].UsesIndex) then
    begin
      mIndex := mClauses[mClause].Semicolon + 1;
      Inc(mClause);
      mAfterDot := False;
      Continue;
    end;
    if not IsTrivia(ATokens[mIndex]) then
    begin
      if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and not mAfterDot then
      begin
        Result.AddOrSetValue(LowerCase(ATokens[mIndex].Text.TrimLeft(['&'])), True);
      end;
      mAfterDot := ATokens[mIndex].IsSymbol('.');
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Steht jeder Eintrag der Liste zwischen uses (AUses) und ASemicolon in einer eigenen Zeile (mindestens
/// zwei Einträge, kein Komma mit einem Eintrag dahinter in derselben Zeile)?</summary>
function OnePerLine(const ATokens: TArray<TPascalToken>; AUses, ASemicolon: Integer): Boolean;
var
  mIndex, mNext, mCommas: Integer;
begin
  mCommas := 0;
  for mIndex := AUses + 1 to ASemicolon - 1 do
  begin
    if ATokens[mIndex].IsSymbol(',') then
    begin
      Inc(mCommas);
      mNext := NextCodeAfter(ATokens, mIndex);
      if (mNext < ASemicolon) and (ATokens[mNext].StartPos.Line = ATokens[mIndex].EndPos.Line) then
      begin
        Exit(False);
      end;
    end;
  end;
  Result := mCommas > 0;
end;

/// <summary>Kommt ", AUnitName" hinter den letzten Eintrag (ALastName) in dessen Zeile? Ja, wenn die Liste nicht
/// einen Eintrag je Zeile führt, das Semikolon direkt dahinter in derselben Zeile steht (kein Kommentar dazwischen)
/// und die Zeile kürzer als TUsesRewrite.cDefaultLineLength bleibt.</summary>
function FitsBehind(const ATokens: TArray<TPascalToken>; AUses, ALastName, ASemicolon: Integer;
  const AUnitName: string): Boolean;
begin
  Result := (ASemicolon = ALastName + 1) and (ATokens[ASemicolon].StartPos.Line = ATokens[ALastName].EndPos.Line) and
    (ATokens[ASemicolon].StartPos.Character + Length(', ' + AUnitName + ';') <= TUsesRewrite.cDefaultLineLength) and
    not OnePerLine(ATokens, AUses, ASemicolon);
end;

class function TPascalUsesEdits.AddUnit(const ATokens: TArray<TPascalToken>; AOffset: Integer;
  const AUnitName, ALineBreak: string; out AEdit: TTextEdit): Boolean;
var
  mStart, mUsesIndex, mSemicolon, mLastName: Integer;
  mNames: TArray<string>;
  mIndent: string;
begin
  mStart := TPascalUses.SectionStart(ATokens, AOffset);
  if mStart < 0 then
  begin
    Exit(False);
  end;
  mUsesIndex := NextCodeAfter(ATokens, mStart);
  if (mUsesIndex <= High(ATokens)) and (ATokens[mUsesIndex].IsKeyword('uses')) then
  begin
    mNames := nil;
    mSemicolon := TPascalUses.ReadNames(ATokens, mUsesIndex, mNames);
    if mSemicolon < 0 then
    begin
      Exit(False);
    end;
    mLastName := mSemicolon - 1;
    while (mLastName > mUsesIndex) and IsTrivia(ATokens[mLastName]) do
    begin
      Dec(mLastName);
    end;
    if (ATokens[mLastName].StartPos.Line > ATokens[mUsesIndex].StartPos.Line) and
      not FitsBehind(ATokens, mUsesIndex, mLastName, mSemicolon, AUnitName) then
    begin
      // Mehrzeilige Liste mit einem Eintrag je Zeile oder voller letzter Zeile: eigene Zeile, eingerückt wie die
      // Zeile des letzten Eintrags.
      while (mLastName > mUsesIndex) and (ATokens[mLastName - 1].StartPos.Line = ATokens[mLastName].StartPos.Line) do
      begin
        Dec(mLastName);
      end;
      mIndent := StringOfChar(' ', ATokens[mLastName].StartPos.Character);
      AEdit := TTextEdit.Create(TTextRange.Create(ATokens[mSemicolon].StartPos, ATokens[mSemicolon].StartPos),
        ',' + ALineBreak + mIndent + AUnitName);
    end
    else
    begin
      AEdit := TTextEdit.Create(TTextRange.Create(ATokens[mSemicolon].StartPos, ATokens[mSemicolon].StartPos),
        ', ' + AUnitName);
    end;
    Exit(True);
  end;
  AEdit := TTextEdit.Create(TTextRange.Create(ATokens[mStart].EndPos, ATokens[mStart].EndPos),
    ALineBreak + ALineBreak + 'uses' + ALineBreak + '  ' + AUnitName + ';');
  Result := True;
end;

class function TPascalUsesEdits.AddMissingUnit(const ATokens: TArray<TPascalToken>; AOffset: Integer;
  const AUnitName: string; const ANamespaces: TArray<string>; const ALineBreak: string;
  out AEdit: TTextEdit): Boolean;
var
  mUsed: TArray<string>;
  mShort: string;
begin
  mUsed := TPascalUses.UsedUnits(ATokens);
  mShort := Copy(AUnitName, LastDelimiter('.', AUnitName) + 1, MaxInt);
  if TPascalUses.IsUsed(mUsed, AUnitName, ANamespaces) or TPascalUses.IsUsed(mUsed, mShort, nil) then
  begin
    Exit(False);
  end;
  Result := AddUnit(ATokens, AOffset, AUnitName, ALineBreak, AEdit);
end;

class function TPascalUsesEdits.Organize(const ATokens: TArray<TPascalToken>; const AText: string; ASort: Boolean;
  const ALineBreak: string; out AEdits: TArray<TTextEdit>; AByNamespace: Boolean): Boolean;
var
  mOptions: TUsesRewrite;
begin
  mOptions := Default(TUsesRewrite);
  mOptions.Dedupe := True;
  mOptions.Sort := ASort;
  mOptions.ByNamespace := AByNamespace;
  Result := Rewrite(ATokens, AText, mOptions, ALineBreak, AEdits);
end;

/// <summary>Eintrag ab ACursor bis zum nächsten Komma (bzw. ASemicolon) mit seinem Quelltext; ACursor steht
/// danach auf dem Komma bzw. auf ASemicolon.</summary>
function ReadItem(const ATokens: TArray<TPascalToken>; const AText: string; var ACursor: Integer;
  ASemicolon: Integer): TUsesItem;
var
  mFirst, mLast: Integer;
  mAfterIn: Boolean;
begin
  Result := Default(TUsesItem);
  mFirst := ACursor;
  mLast := ACursor;
  mAfterIn := False;
  while (ACursor < ASemicolon) and not ATokens[ACursor].IsSymbol(',') do
  begin
    if ATokens[ACursor].IsKeyword('in') then
    begin
      mAfterIn := True;
    end
    else if not mAfterIn and ((ATokens[ACursor].Kind = TPascalTokenKind.Identifier) or
      ATokens[ACursor].IsSymbol('.')) then
    begin
      Result.Name := Result.Name + ATokens[ACursor].Text;
    end;
    mLast := ACursor;
    Inc(ACursor);
  end;
  Result.Text := Copy(AText, ATokens[mFirst].Offset + 1, TokenEnd(ATokens[mLast]) - ATokens[mFirst].Offset);
end;

/// <summary>Einträge der Liste zwischen uses (AIndex) und ASemicolon, Trennzeichen sind die Kommas.</summary>
function ReadItems(const ATokens: TArray<TPascalToken>; const AText: string; AIndex, ASemicolon: Integer):
  TArray<TUsesItem>;
var
  mCursor: Integer;
  mItem: TUsesItem;
begin
  Result := nil;
  mCursor := NextCodeAfter(ATokens, AIndex);
  while mCursor < ASemicolon do
  begin
    mItem := ReadItem(ATokens, AText, mCursor, ASemicolon);
    mItem.Order := Length(Result);
    Result := Result + [mItem];
    if mCursor < ASemicolon then
    begin
      mCursor := NextCodeAfter(ATokens, mCursor);
    end;
  end;
end;

/// <summary>Haben AKept andere Einträge oder eine andere Reihenfolge als AItems?</summary>
function OrderChanged(const AItems, AKept: TArray<TUsesItem>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(AKept) <> Length(AItems);
  for mIndex := 0 to High(AKept) do
  begin
    if AKept[mIndex].Order <> mIndex then
    begin
      Result := True;
    end;
  end;
end;

/// <summary>Quelltext der Einträge AKept, getrennt durch ASeparator.</summary>
function JoinItems(const AKept: TArray<TUsesItem>; const ASeparator: string): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(AKept) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ASeparator;
    end;
    Result := Result + AKept[mIndex].Text;
  end;
end;

type
  /// <summary>Zustand von TPascalUsesEdits.Rewrite über alle Listen der Datei.</summary>
  TUsesRewriter = record
    Tokens: TArray<TPascalToken>;
    Text: string;
    Options: TUsesRewrite;
    LineBreak: string;
    /// <summary>Namen der bisherigen Listen (für Dedupe).</summary>
    Seen: TArray<string>;
    Edits: TArray<TTextEdit>;
    /// <summary>Mit Sort und DeclaredOf: Namen ohne Punkt davor (NamesWithoutDot), sonst nil.</summary>
    Used: TDictionary<string, Boolean>;
    /// <summary>Je Unit (klein) die Namen aus Used, die sie deklariert; DeclaredOf einmal je Unit.</summary>
    Declared: TDictionary<string, TArray<string>>;
    /// <summary>Namen aus Used, die die Unit AUnitName deklariert (klein).</summary>
    function UsedNamesOf(const AUnitName: string): TArray<string>;
    /// <summary>Welche Einträge vor welchen bleiben müssen, damit Delphi gleichnamige Bezeichner aus derselben Unit
    /// nimmt wie vorher (#3445).</summary>
    function Precedence(const AItems: TArray<TUsesItem>): TUsesPrecedence;
    /// <summary>Sortiert AItems nach den Optionen (mit GroupOf nach Herkunft).</summary>
    procedure Arrange(var AItems: TArray<TUsesItem>);
    /// <summary>Behaltene Einträge, ohne Drop und (mit Dedupe) ohne schon gesehene.</summary>
    function Keep(const AItems: TArray<TUsesItem>): TArray<TUsesItem>;
    /// <summary>Edit für die Liste mit den Einträgen AKept; ohne Einträge entfällt die ganze Liste.</summary>
    function ListEdit(AIndex, ASemicolon: Integer; const AKept: TArray<TUsesItem>): TTextEdit;
    /// <summary>Text hinter uses (AIndex) bis vor das Semikolon nach Herkunft gegliedert (#2794).</summary>
    function GroupedText(AIndex: Integer; const AKept: TArray<TUsesItem>): string;
    /// <summary>Wie RewriteList, aber nach Herkunft gegliedert; Edit nur bei geändertem Text.</summary>
    procedure RewriteGrouped(AIndex, ASemicolon: Integer; const AKept: TArray<TUsesItem>);
    /// <summary>Schreibt die schlichte Liste zwischen uses (AIndex) und ASemicolon um.</summary>
    procedure RewriteList(AIndex, ASemicolon: Integer);
    /// <summary>Eintrag aus den Token AFirst bis ALast.</summary>
    function SectionItem(AFirst, ALast: Integer): TUsesItem;
    /// <summary>Abschnitte der Liste zwischen uses (AIndex) und ASemicolon.</summary>
    function ReadSections(AIndex, ASemicolon: Integer): TArray<TUsesSection>;
    /// <summary>Streicht und sortiert in jedem Abschnitt für sich.</summary>
    procedure ArrangeSections(var ASections: TArray<TUsesSection>);
    /// <summary>Zeilen der Abschnitte; AReflow füllt die Zeilen bis zur Zeilenlänge, sonst bleibt die
    /// Zeilenaufteilung des Quelltexts. Der letzte Eintrag trägt das Semikolon.</summary>
    function SectionLines(const ASections: TArray<TUsesSection>; const AIndent: string;
      AReflow: Boolean): TArray<string>;
    /// <summary>Wie RewriteList für eine Liste mit Kommentar-Abschnitten; ersetzt bis einschließlich Semikolon.
    /// </summary>
    procedure RewriteSections(AIndex, ASemicolon: Integer);
    /// <summary>Schreibt alle uses-Listen der Datei um.</summary>
    procedure RewriteLists;
  end;

{ TUsesRewriter }

function TUsesRewriter.UsedNamesOf(const AUnitName: string): TArray<string>;
var
  mKey, mName: string;
begin
  mKey := LowerCase(AUnitName);
  if Declared.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  Result := nil;
  for mName in Options.DeclaredOf(AUnitName) do
  begin
    if Used.ContainsKey(LowerCase(mName)) then
    begin
      Result := Result + [LowerCase(mName)];
    end;
  end;
  Declared.Add(mKey, Result);
end;

function TUsesRewriter.Precedence(const AItems: TArray<TUsesItem>): TUsesPrecedence;
var
  mWinner: TDictionary<string, Integer>;
  mNames: TArray<TArray<string>>;
  mIndex, mLast: Integer;
  mName: string;
begin
  Result := nil;
  if (Used = nil) or (Length(AItems) < 2) then
  begin
    Exit;
  end;
  SetLength(mNames, Length(AItems));
  mWinner := TDictionary<string, Integer>.Create;
  try
    // Die zuletzt genannte Unit, die einen Namen deklariert, liefert ihn.
    for mIndex := 0 to High(AItems) do
    begin
      mNames[mIndex] := UsedNamesOf(AItems[mIndex].Name);
      for mName in mNames[mIndex] do
      begin
        mWinner.AddOrSetValue(mName, mIndex);
      end;
    end;
    for mIndex := 0 to High(AItems) do
    begin
      for mName in mNames[mIndex] do
      begin
        mLast := mWinner[mName];
        if mLast <> mIndex then
        begin
          if Result = nil then
          begin
            SetLength(Result, Length(AItems), Length(AItems));
          end;
          Result[mIndex][mLast] := True;
        end;
      end;
    end;
  finally
    mWinner.Free;
  end;
end;

procedure TUsesRewriter.Arrange(var AItems: TArray<TUsesItem>);
var
  mIndex: Integer;
begin
  if Assigned(Options.GroupOf) then
  begin
    for mIndex := 0 to High(AItems) do
    begin
      AItems[mIndex].Group := Options.GroupOf(AItems[mIndex].Name);
    end;
  end;
  SortItems(AItems, Precedence(AItems), Assigned(Options.GroupOf), Options.ByNamespace);
end;

function TUsesRewriter.Keep(const AItems: TArray<TUsesItem>): TArray<TUsesItem>;
var
  mItem: TUsesItem;
begin
  Result := nil;
  for mItem in AItems do
  begin
    if not MatchText(mItem.Name, Options.Drop) and not (Options.Dedupe and MatchText(mItem.Name, Seen)) then
    begin
      Result := Result + [mItem];
      Seen := Seen + [mItem.Name];
    end;
  end;
  if Options.Sort and not Assigned(Options.GroupOf) then
  begin
    Arrange(Result);
  end;
end;

function TUsesRewriter.ListEdit(AIndex, ASemicolon: Integer; const AKept: TArray<TUsesItem>): TTextEdit;
var
  mFirst, mLast: Integer;
  mSeparator: string;
begin
  if AKept = nil then
  begin
    Exit(TTextEdit.Create(TTextRange.Create(Tokens[AIndex].StartPos, Tokens[ASemicolon].EndPos), ''));
  end;
  mFirst := NextCodeAfter(Tokens, AIndex);
  // Bis zum Semikolon, damit ein Kommentar am letzten Eintrag nicht doppelt erscheint.
  mLast := ASemicolon - 1;
  mSeparator := ', ';
  if Tokens[mLast].StartPos.Line > Tokens[AIndex].StartPos.Line then
  begin
    mSeparator := ',' + LineBreak + StringOfChar(' ', Tokens[mFirst].StartPos.Character);
  end;
  Result := TTextEdit.Create(TTextRange.Create(Tokens[mFirst].StartPos, Tokens[mLast].EndPos),
    JoinItems(AKept, mSeparator));
end;

procedure TUsesRewriter.RewriteList(AIndex, ASemicolon: Integer);
var
  mItems, mKept: TArray<TUsesItem>;
begin
  mItems := ReadItems(Tokens, Text, AIndex, ASemicolon);
  if mItems = nil then
  begin
    Exit;
  end;
  mKept := Keep(mItems);
  if Options.Sort and Assigned(Options.GroupOf) then
  begin
    RewriteGrouped(AIndex, ASemicolon, mKept);
  end
  else if OrderChanged(mItems, mKept) then
  begin
    Edits := Edits + [ListEdit(AIndex, ASemicolon, mKept)];
  end;
end;

/// <summary>Einrückung der Einträge: Spalte des ersten Eintrags, wenn er unter uses steht, sonst zwei mehr als
/// uses.</summary>
function ItemIndent(const ATokens: TArray<TPascalToken>; AIndex: Integer): Integer;
var
  mFirst: Integer;
begin
  mFirst := NextCodeAfter(ATokens, AIndex);
  Result := ATokens[AIndex].StartPos.Character + 2;
  if (mFirst <= High(ATokens)) and (ATokens[mFirst].StartPos.Line > ATokens[AIndex].StartPos.Line) then
  begin
    Result := ATokens[mFirst].StartPos.Character;
  end;
end;

/// <summary>Kommentare zwischen uses (AIndex) und dem ersten Eintrag, die keine Gruppenkommentare sind.</summary>
function LeadingComments(const ATokens: TArray<TPascalToken>; AIndex: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := AIndex + 1;
  while (mIndex <= High(ATokens)) and IsTrivia(ATokens[mIndex]) do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Comment) and not TUsesGroups.IsLabel(ATokens[mIndex].Text) then
    begin
      Result := Result + [ATokens[mIndex].Text];
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Zeilen der Gruppe: Einträge mit Komma (außer ALast für den letzten Eintrag der Liste), umbrochen
/// vor AMaxLength.</summary>
function GroupLines(const AItems: TArray<string>; const AIndent: string; AMaxLength: Integer;
  ALastOfList: Boolean): TArray<string>;
var
  mIndex: Integer;
  mLine, mPart: string;
begin
  Result := nil;
  mLine := '';
  for mIndex := 0 to High(AItems) do
  begin
    mPart := AItems[mIndex];
    if not (ALastOfList and (mIndex = High(AItems))) then
    begin
      mPart := mPart + ',';
    end;
    if (mLine <> '') and (Length(mLine) + 1 + Length(mPart) > AMaxLength) then
    begin
      Result := Result + [mLine];
      mLine := '';
    end;
    if mLine = '' then
    begin
      mLine := AIndent + mPart;
    end
    else
    begin
      mLine := mLine + ' ' + mPart;
    end;
  end;
  if mLine <> '' then
  begin
    Result := Result + [mLine];
  end;
end;

/// <summary>Anzahl verschiedener Gruppen in den sortierten Einträgen.</summary>
function GroupCount(const AItems: TArray<TUsesItem>): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to High(AItems) do
  begin
    if (mIndex = 0) or (AItems[mIndex].Group <> AItems[mIndex - 1].Group) then
    begin
      Inc(Result);
    end;
  end;
end;

function TUsesRewriter.GroupedText(AIndex: Integer; const AKept: TArray<TUsesItem>): string;
var
  mIndent, mComment: string;
  mLines, mNames: TArray<string>;
  mFirst, mLast, mMaxLength: Integer;
  mLabels: Boolean;
begin
  mIndent := StringOfChar(' ', ItemIndent(Tokens, AIndex));
  mMaxLength := Options.MaxLineLength;
  if mMaxLength <= 0 then
  begin
    mMaxLength := TUsesRewrite.cDefaultLineLength;
  end;
  mLabels := (Options.GroupStyle = TUsesGroupStyle.Comments) and (GroupCount(AKept) > 1);
  mLines := nil;
  for mComment in LeadingComments(Tokens, AIndex) do
  begin
    mLines := mLines + [mIndent + mComment];
  end;
  mFirst := 0;
  while mFirst <= High(AKept) do
  begin
    mLast := mFirst;
    mNames := nil;
    while (mLast <= High(AKept)) and (AKept[mLast].Group = AKept[mFirst].Group) do
    begin
      mNames := mNames + [Trim(AKept[mLast].Text)];
      Inc(mLast);
    end;
    if mLabels then
    begin
      mLines := mLines + [mIndent + TUsesGroups.LabelOf(AKept[mFirst].Group)];
    end;
    mLines := mLines + GroupLines(mNames, mIndent, mMaxLength, mLast > High(AKept));
    mFirst := mLast;
  end;
  Result := LineBreak + string.Join(LineBreak, mLines);
end;

procedure TUsesRewriter.RewriteGrouped(AIndex, ASemicolon: Integer; const AKept: TArray<TUsesItem>);
var
  mSorted: TArray<TUsesItem>;
  mStart: Integer;
  mOld, mNew: string;
begin
  if AKept = nil then
  begin
    Edits := Edits + [ListEdit(AIndex, ASemicolon, nil)];
    Exit;
  end;
  mSorted := Copy(AKept);
  Arrange(mSorted);
  mNew := GroupedText(AIndex, mSorted);
  mStart := TokenEnd(Tokens[AIndex]);
  mOld := Copy(Text, mStart + 1, Tokens[ASemicolon].Offset - mStart);
  if mNew <> mOld then
  begin
    Edits := Edits + [TTextEdit.Create(TTextRange.Create(Tokens[AIndex].EndPos, Tokens[ASemicolon].StartPos),
      mNew)];
  end;
end;

function IsLineComment(const AToken: TPascalToken): Boolean;
begin
  Result := (AToken.Kind = TPascalTokenKind.Comment) and StartsStr('//', AToken.Text);
end;

/// <summary>Gruppenkommentar, den das Gliedern nach Herkunft selbst schreibt (und neu setzt)?</summary>
function IsOwnLabel(const AToken: TPascalToken; AGrouped: Boolean): Boolean;
begin
  Result := AGrouped and TUsesGroups.IsLabel(AToken.Text);
end;

/// <summary>Braucht die Liste zwischen uses (AIndex) und ASemicolon Abschnitte? Ja bei einem Kommentar hinter dem
/// ersten Eintrag, der nicht im Eintrag selbst steht (wie {Form1} hinter in 'Main.pas'): //-Kommentar, Kommentar
/// in eigener Zeile oder hinter einem Komma.</summary>
function HasSectionComments(const ATokens: TArray<TPascalToken>; AIndex, ASemicolon: Integer;
  AGrouped: Boolean): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := NextCodeAfter(ATokens, AIndex) + 1 to ASemicolon - 1 do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Comment) and not IsOwnLabel(ATokens[mIndex], AGrouped) and
      (IsLineComment(ATokens[mIndex]) or ATokens[mIndex - 1].IsSymbol(',') or
      (ATokens[mIndex].StartPos.Line > ATokens[mIndex - 1].EndPos.Line)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Letztes Token des Eintrags ab AFirst vor dem Komma bzw. ASemicolon; ein //-Kommentar oder ein
/// Kommentar in einer späteren Zeile gehört nicht mehr dazu.</summary>
function SectionItemEnd(const ATokens: TArray<TPascalToken>; AFirst, ASemicolon: Integer): Integer;
var
  mIndex: Integer;
begin
  Result := AFirst;
  mIndex := AFirst + 1;
  while (mIndex < ASemicolon) and not ATokens[mIndex].IsSymbol(',') do
  begin
    if IsLineComment(ATokens[mIndex]) or (ATokens[mIndex].StartPos.Line > ATokens[Result].EndPos.Line) then
    begin
      Break;
    end;
    Result := mIndex;
    Inc(mIndex);
  end;
end;

/// <summary>Kommentar AToken in die Abschnitte: in der Zeile des letzten Eintrags (ALine) hängt er an diesem,
/// sonst ist er eine Kommentarzeile, die einen neuen Abschnitt beginnt.</summary>
procedure AddSectionComment(var ASection: TUsesSection; var ASections: TArray<TUsesSection>;
  const AToken: TPascalToken; ALine: Integer);
var
  mLast: Integer;
begin
  mLast := High(ASection.Items);
  if (mLast >= 0) and (AToken.StartPos.Line = ALine) then
  begin
    if ASection.Items[mLast].Comment <> '' then
    begin
      ASection.Items[mLast].Comment := ASection.Items[mLast].Comment + ' ';
    end;
    ASection.Items[mLast].Comment := ASection.Items[mLast].Comment + AToken.Text;
    Exit;
  end;
  if mLast >= 0 then
  begin
    ASections := ASections + [ASection];
    ASection := Default(TUsesSection);
  end;
  ASection.Heading := ASection.Heading + [AToken.Text];
end;

function TUsesRewriter.SectionItem(AFirst, ALast: Integer): TUsesItem;
var
  mIndex: Integer;
  mAfterIn: Boolean;
begin
  Result := Default(TUsesItem);
  mAfterIn := False;
  for mIndex := AFirst to ALast do
  begin
    if Tokens[mIndex].IsKeyword('in') then
    begin
      mAfterIn := True;
    end
    else if not mAfterIn and ((Tokens[mIndex].Kind = TPascalTokenKind.Identifier) or Tokens[mIndex].IsSymbol('.')) then
    begin
      Result.Name := Result.Name + Tokens[mIndex].Text;
    end;
  end;
  Result.Text := Copy(Text, Tokens[AFirst].Offset + 1, TokenEnd(Tokens[ALast]) - Tokens[AFirst].Offset);
  Result.Line := Tokens[AFirst].StartPos.Line;
end;

function TUsesRewriter.ReadSections(AIndex, ASemicolon: Integer): TArray<TUsesSection>;
var
  mIndex, mLast, mLine: Integer;
  mSection: TUsesSection;
  mItem: TUsesItem;
begin
  Result := nil;
  mSection := Default(TUsesSection);
  // Zeile, in der der letzte Eintrag bzw. sein Komma endet: Kommentare dort hängen am Eintrag.
  mLine := -1;
  mIndex := AIndex + 1;
  while mIndex < ASemicolon do
  begin
    if Tokens[mIndex].IsSymbol(',') then
    begin
      mLine := Tokens[mIndex].EndPos.Line;
    end
    else if Tokens[mIndex].Kind = TPascalTokenKind.Comment then
    begin
      if not IsOwnLabel(Tokens[mIndex], Options.Sort and Assigned(Options.GroupOf)) then
      begin
        AddSectionComment(mSection, Result, Tokens[mIndex], mLine);
      end;
    end
    else
    begin
      mLast := SectionItemEnd(Tokens, mIndex, ASemicolon);
      mItem := SectionItem(mIndex, mLast);
      mItem.Order := Length(mSection.Items);
      mSection.Items := mSection.Items + [mItem];
      mLine := Tokens[mLast].EndPos.Line;
      mIndex := mLast;
    end;
    Inc(mIndex);
  end;
  Result := Result + [mSection];
end;

procedure TUsesRewriter.ArrangeSections(var ASections: TArray<TUsesSection>);
var
  mSection: Integer;
begin
  for mSection := 0 to High(ASections) do
  begin
    ASections[mSection].Items := Keep(ASections[mSection].Items);
    if Options.Sort and Assigned(Options.GroupOf) then
    begin
      Arrange(ASections[mSection].Items);
    end;
  end;
end;

/// <summary>Abschnitt und Stelle des letzten Eintrags; -1, wenn kein Eintrag bleibt.</summary>
function LastSection(const ASections: TArray<TUsesSection>): Integer;
begin
  Result := High(ASections);
  while (Result >= 0) and (ASections[Result].Items = nil) do
  begin
    Dec(Result);
  end;
end;

/// <summary>Beginnt der Eintrag AItem eine neue Zeile? AReflow: bei voller Zeile oder neuer Gruppe (AGrouped);
/// sonst, wo er auch im Quelltext in einer neuen Zeile stand.</summary>
function StartsLine(const ALine, APiece: string; const AItem, APrevious: TUsesItem; AReflow, AGrouped: Boolean;
  AMaxLength: Integer): Boolean;
begin
  if ALine = '' then
  begin
    Result := False;
  end
  else if AReflow then
  begin
    Result := (AGrouped and (AItem.Group <> APrevious.Group)) or (Length(ALine) + 1 + Length(APiece) > AMaxLength);
  end
  else
  begin
    Result := AItem.Line <> APrevious.Line;
  end;
end;

/// <summary>Hängt die angefangene Zeile ALine an ALines an (wenn es eine gibt) und leert sie.</summary>
procedure FlushLine(var ALines: TArray<string>; var ALine: string);
begin
  if ALine <> '' then
  begin
    ALines := ALines + [ALine];
    ALine := '';
  end;
end;

/// <summary>Setzt APiece (Eintrag mit Komma bzw. Semikolon) und den Kommentar AComment in die Zeile ALine; hinter
/// einem //-Kommentar geht es in der nächsten Zeile weiter.</summary>
procedure PutPiece(var ALines: TArray<string>; var ALine: string; const AIndent, APiece, AComment: string);
begin
  if ALine = '' then
  begin
    ALine := AIndent + APiece;
  end
  else
  begin
    ALine := ALine + ' ' + APiece;
  end;
  if AComment <> '' then
  begin
    ALine := ALine + ' ' + AComment;
    if Pos('//', AComment) > 0 then
    begin
      FlushLine(ALines, ALine);
    end;
  end;
end;

function TUsesRewriter.SectionLines(const ASections: TArray<TUsesSection>; const AIndent: string;
  AReflow: Boolean): TArray<string>;
var
  mLastSection, mSection, mIndex, mMaxLength: Integer;
  mLine, mPiece, mHeading: string;
  mItems: TArray<TUsesItem>;
begin
  Result := nil;
  mMaxLength := Options.MaxLineLength;
  if mMaxLength <= 0 then
  begin
    mMaxLength := TUsesRewrite.cDefaultLineLength;
  end;
  mLastSection := LastSection(ASections);
  mLine := '';
  for mSection := 0 to High(ASections) do
  begin
    // Jeder Abschnitt beginnt eine neue Zeile.
    FlushLine(Result, mLine);
    for mHeading in ASections[mSection].Heading do
    begin
      Result := Result + [AIndent + mHeading];
    end;
    mItems := ASections[mSection].Items;
    for mIndex := 0 to High(mItems) do
    begin
      mPiece := mItems[mIndex].Text + ',';
      if (mSection = mLastSection) and (mIndex = High(mItems)) then
      begin
        mPiece := mItems[mIndex].Text + ';';
      end;
      if (mIndex > 0) and StartsLine(mLine, mPiece, mItems[mIndex], mItems[mIndex - 1], AReflow,
        Assigned(Options.GroupOf), mMaxLength) then
      begin
        FlushLine(Result, mLine);
      end;
      PutPiece(Result, mLine, AIndent, mPiece, mItems[mIndex].Comment);
    end;
  end;
  FlushLine(Result, mLine);
end;

procedure TUsesRewriter.RewriteSections(AIndex, ASemicolon: Integer);
var
  mSections: TArray<TUsesSection>;
  mLines: TArray<string>;
  mIndent, mOld, mNew: string;
  mStart: Integer;
begin
  mSections := ReadSections(AIndex, ASemicolon);
  ArrangeSections(mSections);
  mIndent := StringOfChar(' ', ItemIndent(Tokens, AIndex));
  mLines := SectionLines(mSections, mIndent, Options.Sort);
  if LastSection(mSections) < 0 then
  begin
    // Kein Eintrag bleibt: uses entfällt, die Kommentarzeilen bleiben stehen.
    Edits := Edits + [TTextEdit.Create(TTextRange.Create(Tokens[AIndex].StartPos, Tokens[ASemicolon].EndPos),
      TrimLeft(string.Join(LineBreak, mLines)))];
    Exit;
  end;
  mNew := LineBreak + string.Join(LineBreak, mLines);
  if not Options.Sort and (Tokens[NextCodeAfter(Tokens, AIndex)].StartPos.Line = Tokens[AIndex].StartPos.Line) then
  begin
    // Liste begann hinter uses: dort bleibt sie.
    mNew := ' ' + TrimLeft(string.Join(LineBreak, mLines));
  end;
  mStart := TokenEnd(Tokens[AIndex]);
  mOld := Copy(Text, mStart + 1, TokenEnd(Tokens[ASemicolon]) - mStart);
  if mNew <> mOld then
  begin
    Edits := Edits + [TTextEdit.Create(TTextRange.Create(Tokens[AIndex].EndPos, Tokens[ASemicolon].EndPos), mNew)];
  end;
end;

procedure TUsesRewriter.RewriteLists;
var
  mIndex, mSemicolon: Integer;
  mNames: TArray<string>;
begin
  mIndex := 0;
  while mIndex <= High(Tokens) do
  begin
    if not Tokens[mIndex].IsKeyword('uses') then
    begin
      Inc(mIndex);
      Continue;
    end;
    mNames := nil;
    mSemicolon := TPascalUses.ReadNames(Tokens, mIndex, mNames);
    if mSemicolon < 0 then
    begin
      Break;
    end;
    if TPascalUses.HasDirectives(Tokens, mIndex + 1, mSemicolon - 1) then
    begin
      // Unangetastet, aber die Namen zählen für spätere Listen.
      Seen := Seen + mNames;
    end
    else if HasSectionComments(Tokens, mIndex, mSemicolon, Options.Sort and Assigned(Options.GroupOf)) then
    begin
      RewriteSections(mIndex, mSemicolon);
    end
    else
    begin
      RewriteList(mIndex, mSemicolon);
    end;
    mIndex := mSemicolon + 1;
  end;
end;

class function TPascalUsesEdits.Rewrite(const ATokens: TArray<TPascalToken>; const AText: string;
  const AOptions: TUsesRewrite; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
var
  mRewriter: TUsesRewriter;
begin
  mRewriter := Default(TUsesRewriter);
  mRewriter.Tokens := ATokens;
  mRewriter.Text := AText;
  mRewriter.Options := AOptions;
  mRewriter.LineBreak := ALineBreak;
  if AOptions.Sort and Assigned(AOptions.DeclaredOf) then
  begin
    mRewriter.Used := NamesWithoutDot(ATokens, 0, High(ATokens));
    mRewriter.Declared := TDictionary<string, TArray<string>>.Create;
  end;
  try
    mRewriter.RewriteLists;
  finally
    mRewriter.Used.Free;
    mRewriter.Declared.Free;
  end;
  AEdits := mRewriter.Edits;
  Result := AEdits <> nil;
end;

class function TPascalUsesEdits.Organize(const ATokens: TArray<TPascalToken>; const AText: string; ASort: Boolean;
  const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
begin
  Result := Organize(ATokens, AText, ASort, ALineBreak, AEdits, False);
end;

end.
