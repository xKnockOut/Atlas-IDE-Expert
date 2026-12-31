/// <summary>Regeln für Code aus der Zeit vor Unicode: Zeichenzahl als Bytes und Ansi-Funktionen.</summary>
/// <remarks>
/// Regeln für Code aus der Zeit vor Unicode (#117, Gruppe „Migration“). Seit Delphi 2009 ist Char ein WideChar
/// (2 Byte) und string ein UnicodeString:
///   char-count-as-bytes
///                     Length(S) bzw. StrLen(P) als Byteanzahl: Move, FillChar, CopyMemory, MoveMemory,
///                     ZeroMemory, FillMemory, CompareMem, BlockRead/BlockWrite, ReadFile/WriteFile und die
///                     Stream-Methoden Read, ReadBuffer, Write, WriteBuffer mit einem Puffer aus demselben String
///                     (Move(S[1], Buf, Length(S)); auch PChar(S), Pointer(S)^, @S[1]); GetMem bzw. ReallocMem
///                     eines PChar mit Length(S) (+ 1). S ist sicher string, UnicodeString oder WideString, P sicher
///                     PChar bzw. PWideChar; Length(S) darf mit + bzw. - um eine Zahl verschoben sein. Es wird nur
///                     die Hälfte der Zeichen kopiert bzw. Speicher angelegt.
///                     Korrektur: (Length(S) …) * SizeOf(Char); nicht sicher, weil ein Ziel aus AnsiChar dann
///                     überläuft (die Meldung nennt das).
///   ansi-api-call     Aufruf einer …A-Funktion (MessageBoxA, CreateFileA …) mit PAnsiChar(AnsiString(S)) und S
///                     sicher string: Zeichen außerhalb der ANSI-Codepage gehen verloren. Korrektur: Funktion ohne A
///                     (MessageBox) und PChar(S); angeboten, wenn die Funktion nicht aufgelöst ist oder aus einer
///                     Winapi-Unit stammt und kein anderes Argument sicher ein Ansi-Typ ist.
/// Nicht hier: Mischungen von AnsiString und string (string-conversion, W1057/W1058; die Regel schweigt, wenn
/// Compilermeldungen vorliegen) und PChar auf AnsiString bzw. PAnsiChar auf string (suspicious-string-pointer-cast,
/// W1044). Beide Regeln schweigen in inaktiven Zweigen und vor Delphi 2009; {$H-} schaltet sie ab.
/// </remarks>
unit Rules.Internals.Builtin.Migration.Unicode;

interface

uses
  Rules.Contract;

const
  cCharCountAsBytesRuleId = 'char-count-as-bytes';
  cAnsiApiCallRuleId = 'ansi-api-call';

type
  TCharCountAsBytesRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Position des Arguments mit der Byteanzahl in einem Aufruf von ARoutine (0 = erstes Argument)
    /// und der Puffer, die aus dem String stammen müssen; -1 für andere Routinen. AMember: Aufruf als Methode
    /// (Stream.Write).</summary>
    class function CountArgument(const ARoutine: string; AMember: Boolean; out ABuffers: TArray<Integer>): Integer;
      static;
  end;

  TAnsiApiCallRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Name ohne das A einer Ansi-Funktion (MessageBoxA → MessageBox, lstrlenA → lstrlen); '' sonst.
    /// </summary>
    class function NeutralName(const AName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Semantics.NameResolver,
  Rules.Internals.TypedScope,
  Rules.Internals.Builtin.Migration.Shared,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TMigrationUnicodeText = (CountTitle, CountCopies, CountAllocates, MultiplySize, ApiTitle, ApiLoses, UseNeutral);

const
  cTexts: array[TMigrationUnicodeText] of TAtlasText = (
    (De: 'Zeichenzahl als Byteanzahl'; En: 'Character count as byte count'),
    (De: '%s zählt Zeichen, %s erwartet Bytes; seit Delphi 2009 hat ein Char 2 Byte, es wird nur die Hälfte ' +
     'verarbeitet. Ist das Ziel ein AnsiChar-Puffer, braucht es eine Umwandlung statt der doppelten Größe.';
     En: '%s counts characters, %s expects bytes; since Delphi 2009 a Char has 2 bytes, only half is processed. ' +
     'If the target is an AnsiChar buffer, it needs a conversion instead of the doubled size.'),
    (De: '%s zählt Zeichen, %s legt Bytes an; für %s (%s) ist der Speicher halb so groß wie nötig.';
     En: '%s counts characters, %s allocates bytes; for %s (%s) the memory is half the size needed.'),
    (De: 'Mit SizeOf(Char) malnehmen'; En: 'Multiply by SizeOf(Char)'),
    (De: 'Ansi-Funktion mit umgewandeltem string'; En: 'Ansi function with converted string'),
    (De: '%s bekommt %s als AnsiString; Zeichen außerhalb der ANSI-Codepage gehen verloren. %s nimmt den string ' +
     'unverändert.';
     En: '%s gets %s as AnsiString; characters outside the ANSI code page are lost. %s takes the string unchanged.'),
    (De: '%s mit PChar verwenden'; En: 'Use %s with PChar'));

{$SCOPEDENUMS OFF}

function NodeRange(ANode: TSyntaxNode): TTextRange;
begin
  Result := TTextRange.Create(ANode.StartPos, ANode.EndPos);
end;

/// <summary>Alle Aufrufe unter ARoot in Quelltextreihenfolge, ohne Rekursion.</summary>
function CallsOf(ARoot: TSyntaxNode): TArray<TSyntaxNode>;
var
  mPending: TStack<TSyntaxNode>;
  mNode: TSyntaxNode;
  mIndex: Integer;
begin
  Result := nil;
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(ARoot);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if mNode.Kind = TSyntaxKind.Call then
      begin
        Result := Result + [mNode];
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

/// <summary>Aufruf AName(X) mit genau einem Argument?</summary>
function IsCallOf(ANode: TSyntaxNode; const AName: string): Boolean;
begin
  Result := (ANode.Kind = TSyntaxKind.Call) and (ANode.ChildCount = 2) and
    (ANode[0].Kind = TSyntaxKind.Identifier) and SameText(ANode.Name, AName);
end;

/// <summary>{$H-} bzw. {$LONGSTRINGS OFF} in der Datei: string ist dort ShortString.</summary>
function ShortStrings(const ATokens: TArray<TPascalToken>): Boolean;
var
  mToken: TPascalToken;
  mText: string;
begin
  Result := False;
  for mToken in ATokens do
  begin
    if mToken.Kind = TPascalTokenKind.Directive then
    begin
      mText := UpperCase(StringReplace(mToken.Text, ' ', '', [rfReplaceAll]));
      if ContainsStr(mText, '$H-') or ContainsStr(mText, ',H-') or ContainsStr(mText, '$LONGSTRINGSOFF') then
      begin
        Exit(True);
      end;
    end;
  end;
end;

/// <summary>Prüfung möglich: Baum vorhanden, Delphi ab 2009, kein ShortString.</summary>
function Applicable(const AContext: TRuleContext): Boolean;
begin
  Result := (AContext.Tree <> nil) and (AContext.Tree.Root <> nil) and
    TMigrationTypes.UnicodeAvailable(AContext.DelphiVersion) and not ShortStrings(AContext.Tree.Tokens);
end;

type
  /// <summary>Eine Prüfung einer Datei auf Zeichenzahlen, die als Byteanzahl dienen.</summary>
  TCharCountScan = class
  private
    /// <summary>Datei, die geprüft wird, mit Baum und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Meldungen auf.</summary>
    FReport: IRuleReport;
    /// <summary>Löst Namen und Typen der Datei auf.</summary>
    FScope: TTypedScope;
    /// <summary>Sagt, ob eine Stelle gemeldet werden darf.</summary>
    FMigration: TMigrationScope;
    /// <summary>Length(S) bzw. StrLen(P) in ACount, auch mit + bzw. - um eine Zahl verschoben; ASource ist S bzw.
    /// P.</summary>
    function CountedString(ACount: TSyntaxNode; out ALength, ASource: TSyntaxNode): Boolean;
    /// <summary>Stammt der Puffer ABuffer aus ASource: S, S[…], @S[…], PChar(S), Pointer(S)^ …?</summary>
    function BufferOf(ABuffer, ASource: TSyntaxNode): Boolean;
    /// <summary>Ist das erste Argument von GetMem/ReallocMem sicher ein PChar?</summary>
    function CharPointerTarget(ANode: TSyntaxNode; out ATypeName: string): Boolean;
    /// <summary>Meldung für den Aufruf ANode, dessen Anzahl ALength aus ASource zählt: ohne Puffer (ABuffers = nil) bei
    /// GetMem/ReallocMem auf einen PChar, sonst wenn einer der Puffer aus ASource stammt.</summary>
    function CountMessage(ANode: TSyntaxNode; const ABuffers: TArray<Integer>; ALength, ASource: TSyntaxNode;
      out AMessage: string): Boolean;
    /// <summary>Meldet den Aufruf ANode, wenn seine Byteanzahl die Zeichen eines Strings zählt.</summary>
    procedure CheckCall(ANode: TSyntaxNode);
  public
    /// <summary>Merkt sich die Datei und den Empfänger der Meldungen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft alle Aufrufe der Datei.</summary>
    procedure Run;
  end;

{ TCharCountScan }

constructor TCharCountScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TCharCountScan.CountedString(ACount: TSyntaxNode; out ALength, ASource: TSyntaxNode): Boolean;
var
  mSymbol, mType: TResolvedSymbol;
  mTypeName: string;
begin
  Result := False;
  ALength := TSyntaxNodes.Unparen(ACount);
  if (ALength.Kind = TSyntaxKind.BinaryExpr) and MatchStr(ALength.Name, ['+', '-']) and
    (ALength.ChildCount = 2) then
  begin
    if TSyntaxNodes.Unparen(ALength[1]).Kind = TSyntaxKind.Literal then
    begin
      ALength := TSyntaxNodes.Unparen(ALength[0]);
    end
    else if TSyntaxNodes.Unparen(ALength[0]).Kind = TSyntaxKind.Literal then
    begin
      ALength := TSyntaxNodes.Unparen(ALength[1]);
    end;
  end;
  if not IsCallOf(ALength, 'Length') and not IsCallOf(ALength, 'StrLen') then
  begin
    Exit;
  end;
  ASource := TSyntaxNodes.Unparen(ALength[1]);
  if SameText(ALength.Name, 'Length') then
  begin
    Result := FScope.SureType(ASource, mSymbol, mType) and (mType.Builtin or SameText(mType.UnitName, 'System')) and
      TMigrationTypes.IsUnicodeString(mType.Name);
  end
  else
  begin
    Result := TMigrationTypes.DeclaredTypeName(FScope, FContext, ASource, mTypeName) and
      TMigrationTypes.IsWideCharPointer(mTypeName);
  end;
end;

function TCharCountScan.BufferOf(ABuffer, ASource: TSyntaxNode): Boolean;
var
  mNode: TSyntaxNode;
  mSource: string;
begin
  mSource := FScope.Text(ASource);
  mNode := TSyntaxNodes.Unparen(ABuffer);
  while True do
  begin
    if FScope.Text(mNode) = mSource then
    begin
      Exit(True);
    end;
    if (mNode.Kind in [TSyntaxKind.AddressOf, TSyntaxKind.Dereference]) and (mNode.ChildCount > 0) then
    begin
      mNode := TSyntaxNodes.Unparen(mNode[0]);
    end
    else if (mNode.Kind = TSyntaxKind.IndexAccess) and (mNode.ChildCount > 1) then
    begin
      mNode := TSyntaxNodes.Unparen(mNode[0]);
    end
    else if (mNode.Kind = TSyntaxKind.Call) and (mNode.ChildCount = 2) and
      MatchText(mNode.Name, ['PChar', 'PWideChar', 'Pointer', 'PByte']) then
    begin
      mNode := TSyntaxNodes.Unparen(mNode[1]);
    end
    else
    begin
      Exit(False);
    end;
  end;
end;

function TCharCountScan.CharPointerTarget(ANode: TSyntaxNode; out ATypeName: string): Boolean;
begin
  Result := TMigrationTypes.DeclaredTypeName(FScope, FContext, TSyntaxNodes.Unparen(ANode[1]), ATypeName) and
    TMigrationTypes.IsWideCharPointer(ATypeName);
end;

function TCharCountScan.CountMessage(ANode: TSyntaxNode; const ABuffers: TArray<Integer>; ALength, ASource: TSyntaxNode;
  out AMessage: string): Boolean;
var
  mBuffer: Integer;
  mTypeName: string;
begin
  Result := False;
  if ABuffers = nil then
  begin
    Result := CharPointerTarget(ANode, mTypeName);
    AMessage := cTexts[TMigrationUnicodeText.CountAllocates].Fmt([FScope.Text(ALength), ANode.Name,
      FScope.Text(ANode[1]), mTypeName]);
    Exit;
  end;
  for mBuffer in ABuffers do
  begin
    Result := Result or ((mBuffer + 1 < ANode.ChildCount) and BufferOf(ANode[mBuffer + 1], ASource));
  end;
  AMessage := cTexts[TMigrationUnicodeText.CountCopies].Fmt([FScope.Text(ALength), ANode.Name]);
end;

procedure TCharCountScan.CheckCall(ANode: TSyntaxNode);
var
  mBuffers: TArray<Integer>;
  mCount: Integer;
  mCountNode, mLength, mSource: TSyntaxNode;
  mNewText, mMessage: string;
begin
  if not (ANode[0].Kind in [TSyntaxKind.Identifier, TSyntaxKind.MemberAccess]) then
  begin
    Exit;
  end;
  mCount := TCharCountAsBytesRule.CountArgument(ANode.Name, ANode[0].Kind = TSyntaxKind.MemberAccess, mBuffers);
  if (mCount < 0) or (ANode.ChildCount <= mCount + 1) or not FMigration.Reportable(ANode.StartPos) then
  begin
    Exit;
  end;
  mCountNode := ANode[mCount + 1];
  if not CountedString(mCountNode, mLength, mSource) then
  begin
    Exit;
  end;
  if not CountMessage(ANode, mBuffers, mLength, mSource, mMessage) then
  begin
    Exit;
  end;
  mNewText := FScope.Text(mCountNode);
  if TSyntaxNodes.Unparen(mCountNode).Kind = TSyntaxKind.BinaryExpr then
  begin
    mNewText := '(' + mNewText + ')';
  end;
  FReport.Add(NodeRange(mCountNode), mMessage, TRuleConfidence.High,
    [TRuleFix.Create(cTexts[TMigrationUnicodeText.MultiplySize].Text,
    [TTextEdit.Create(NodeRange(mCountNode), mNewText + ' * SizeOf(Char)')])]);
end;

procedure TCharCountScan.Run;
var
  mNode: TSyntaxNode;
begin
  if not Applicable(FContext) then
  begin
    Exit;
  end;
  FMigration := nil;
  FScope := nil;
  try
    FMigration := TMigrationScope.Create(FContext);
    FScope := TTypedScope.Create(FContext);
    for mNode in CallsOf(FContext.Tree.Root) do
    begin
      CheckCall(mNode);
    end;
  finally
    FScope.Free;
    FMigration.Free;
  end;
end;

{ TCharCountAsBytesRule }

function TCharCountAsBytesRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cCharCountAsBytesRuleId, TRuleSeverity.Warning,
    cTexts[TMigrationUnicodeText.CountTitle].Text);
end;

procedure TCharCountAsBytesRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TCharCountScan;
begin
  mScan := TCharCountScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TCharCountAsBytesRule.CountArgument(const ARoutine: string; AMember: Boolean;
  out ABuffers: TArray<Integer>): Integer;
begin
  Result := -1;
  ABuffers := nil;
  if AMember then
  begin
    if MatchText(ARoutine, ['Read', 'ReadBuffer', 'Write', 'WriteBuffer']) then
    begin
      ABuffers := [0];
      Result := 1;
    end;
  end
  else if MatchText(ARoutine, ['Move', 'CopyMemory', 'MoveMemory', 'CompareMem']) then
  begin
    ABuffers := [0, 1];
    Result := 2;
  end
  else if MatchText(ARoutine, ['FillChar', 'ZeroMemory', 'FillMemory']) then
  begin
    ABuffers := [0];
    Result := 1;
  end
  else if MatchText(ARoutine, ['BlockRead', 'BlockWrite', 'ReadFile', 'WriteFile']) then
  begin
    ABuffers := [1];
    Result := 2;
  end
  else if MatchText(ARoutine, ['GetMem', 'ReallocMem']) then
  begin
    // Kein Puffer aus dem String: Der Zeiger (erstes Argument) muss PChar sein.
    Result := 1;
  end;
end;

/// <summary>Steht das Argument AIndex in AConverted, den Nummern der umgewandelten Argumente?</summary>
function Converted(const AConverted: TArray<Integer>; AIndex: Integer): Boolean;
var
  mEntry: Integer;
begin
  Result := False;
  for mEntry in AConverted do
  begin
    Result := Result or (mEntry = AIndex);
  end;
end;

type
  /// <summary>Eine Prüfung einer Datei auf Ansi-Funktionen, die einen umgewandelten string bekommen.</summary>
  TAnsiApiCallScan = class
  private
    /// <summary>Datei, die geprüft wird, mit Baum und Optionen.</summary>
    FContext: TRuleContext;
    /// <summary>Nimmt die Meldungen auf.</summary>
    FReport: IRuleReport;
    /// <summary>Löst Namen und Typen der Datei auf.</summary>
    FScope: TTypedScope;
    /// <summary>Sagt, ob eine Stelle gemeldet werden darf.</summary>
    FMigration: TMigrationScope;
    /// <summary>PAnsiChar(AnsiString(S)) mit S sicher string; AString ist S.</summary>
    function ConvertedString(AArgument: TSyntaxNode; out AString: TSyntaxNode): Boolean;
    /// <summary>Ist AArgument sicher ein Ansi-Typ (PAnsiChar, AnsiString, AnsiChar …)?</summary>
    function SureAnsi(AArgument: TSyntaxNode): Boolean;
    /// <summary>Darf die Korrektur auf die Funktion ohne A umstellen?</summary>
    function NeutralAllowed(ANode: TSyntaxNode; const AConverted: TArray<Integer>): Boolean;
    /// <summary>Meldet den Aufruf ANode einer Ansi-Funktion mit mindestens einem umgewandelten string.</summary>
    procedure CheckCall(ANode: TSyntaxNode);
  public
    /// <summary>Merkt sich die Datei und den Empfänger der Meldungen.</summary>
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <summary>Prüft alle Aufrufe der Datei.</summary>
    procedure Run;
  end;

{ TAnsiApiCallScan }

constructor TAnsiApiCallScan.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
end;

function TAnsiApiCallScan.ConvertedString(AArgument: TSyntaxNode; out AString: TSyntaxNode): Boolean;
var
  mInner: TSyntaxNode;
  mSymbol, mType: TResolvedSymbol;
begin
  Result := False;
  mInner := TSyntaxNodes.Unparen(AArgument);
  if not IsCallOf(mInner, 'PAnsiChar') then
  begin
    Exit;
  end;
  mInner := TSyntaxNodes.Unparen(mInner[1]);
  if not IsCallOf(mInner, 'AnsiString') then
  begin
    Exit;
  end;
  AString := TSyntaxNodes.Unparen(mInner[1]);
  Result := FScope.SureType(AString, mSymbol, mType) and (mType.Builtin or SameText(mType.UnitName, 'System')) and
    TMigrationTypes.IsUnicodeString(mType.Name);
end;

function TAnsiApiCallScan.SureAnsi(AArgument: TSyntaxNode): Boolean;
var
  mTypeName: string;
begin
  Result := TMigrationTypes.DeclaredTypeName(FScope, FContext, TSyntaxNodes.Unparen(AArgument), mTypeName) and
    ContainsText(mTypeName, 'Ansi');
end;

function TAnsiApiCallScan.NeutralAllowed(ANode: TSyntaxNode; const AConverted: TArray<Integer>): Boolean;
var
  mTarget: TResolvedSymbol;
  mIndex: Integer;
begin
  mTarget := FScope.Resolver.Resolve(FContext.Tree, FScope.FileName, ANode[0].StartPos);
  Result := not mTarget.Found or StartsText('Winapi.', mTarget.UnitName);
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    if Result and not Converted(AConverted, mIndex) and SureAnsi(ANode[mIndex]) then
    begin
      Result := False;
    end;
  end;
end;

procedure TAnsiApiCallScan.CheckCall(ANode: TSyntaxNode);
var
  mNeutral, mFirst: string;
  mIndex: Integer;
  mString: TSyntaxNode;
  mConverted: TArray<Integer>;
  mEdits: TArray<TTextEdit>;
  mFixes: TArray<TRuleFix>;
begin
  if ANode[0].Kind <> TSyntaxKind.Identifier then
  begin
    Exit;
  end;
  mNeutral := TAnsiApiCallRule.NeutralName(ANode.Name);
  if (mNeutral = '') or not FMigration.Reportable(ANode.StartPos) then
  begin
    Exit;
  end;
  mConverted := nil;
  mEdits := [TTextEdit.Create(NodeRange(ANode[0]), mNeutral)];
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    if ConvertedString(ANode[mIndex], mString) then
    begin
      if mConverted = nil then
      begin
        mFirst := FScope.Text(mString);
      end;
      mConverted := mConverted + [mIndex];
      mEdits := mEdits + [TTextEdit.Create(NodeRange(ANode[mIndex]), 'PChar(' + FScope.Text(mString) + ')')];
    end;
  end;
  if mConverted = nil then
  begin
    Exit;
  end;
  mFixes := nil;
  if NeutralAllowed(ANode, mConverted) then
  begin
    mFixes := [TRuleFix.Create(cTexts[TMigrationUnicodeText.UseNeutral].Fmt([mNeutral]), mEdits)];
  end;
  FReport.Add(NodeRange(ANode[0]), cTexts[TMigrationUnicodeText.ApiLoses].Fmt([ANode.Name, mFirst, mNeutral]),
    TRuleConfidence.High, mFixes);
end;

procedure TAnsiApiCallScan.Run;
var
  mNode: TSyntaxNode;
begin
  if not Applicable(FContext) then
  begin
    Exit;
  end;
  FMigration := nil;
  FScope := nil;
  try
    FMigration := TMigrationScope.Create(FContext);
    FScope := TTypedScope.Create(FContext);
    for mNode in CallsOf(FContext.Tree.Root) do
    begin
      CheckCall(mNode);
    end;
  finally
    FScope.Free;
    FMigration.Free;
  end;
end;

{ TAnsiApiCallRule }

function TAnsiApiCallRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cAnsiApiCallRuleId, TRuleSeverity.Warning,
    cTexts[TMigrationUnicodeText.ApiTitle].Text);
end;

procedure TAnsiApiCallRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mScan: TAnsiApiCallScan;
begin
  mScan := TAnsiApiCallScan.Create(AContext, AReport);
  try
    mScan.Run;
  finally
    mScan.Free;
  end;
end;

class function TAnsiApiCallRule.NeutralName(const AName: string): string;
begin
  Result := '';
  // Kleinbuchstabe oder Ziffer vor dem A: MessageBoxA, lstrlenA, RegOpenKeyExA, nicht DATA oder LeseDATA.
  if (Length(AName) >= 3) and (AName[Length(AName)] = 'A') and
    CharInSet(AName[Length(AName) - 1], ['a'..'z', '0'..'9']) and CharInSet(AName[1], ['A'..'Z', 'a'..'z']) then
  begin
    Result := Copy(AName, 1, Length(AName) - 1);
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Migration.Unicode', cTexts);

end.
