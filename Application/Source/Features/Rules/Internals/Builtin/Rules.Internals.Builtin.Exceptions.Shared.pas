/// <summary>Gemeinsame Teile der Ausnahmeregeln: Bereiche und Handler eines except-Teils.</summary>
/// <remarks>
/// Gemeinsame Teile der Regeln aus Rules.Internals.Builtin.Exceptions (#3096).
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.Shared;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TExceptionsText = (GenericTitle, Generic, CatchAllTitle, CatchAll, FreedTitle, OwnedByHandler, OwnedByRtl,
    DestructorTitle, InheritedSkipped, LeavesDestructor, OrderTitle, MoveBefore, AlreadyHandled, AncestorHandled,
    ReraiseTitle, ReplaceRaise, Reraise, BareRaiseTitle, BareRaise, TryTitle, MoveBeforeTry, TryBeforeInherited,
    RewrappedTitle, Rewrapped, RewrappedGeneric);

const
  /// <summary>Kennung der Regel, vor der generic-exception-raised an derselben Stelle zurücktritt.</summary>
  cExceptionRewrappedRuleId = 'exception-rewrapped';
  cTexts: array[TExceptionsText] of TAtlasText = (
    (De: 'raise Exception statt einer eigenen Exception-Klasse';
     En: 'raise Exception instead of an own exception class'),
    (De: 'raise Exception lässt sich nicht gezielt abfangen; eine eigene Klasse (z. B. EKundeNichtGefunden = ' +
      'class(Exception)) oder eine passende der RTL verwenden';
     En: 'raise Exception cannot be caught specifically; use an own class (e.g. ECustomerNotFound = ' +
      'class(Exception)) or a suitable one from the RTL'),
    (De: 'on E: Exception do ohne raise'; En: 'on E: Exception do without raise'),
    (De: 'Bibliothekscode fängt jede Exception ab, ohne sie weiterzuwerfen; der Aufrufer erfährt nichts vom Fehler. ' +
      'Gezielt abfangen, den Fehler melden oder mit raise weiterwerfen';
     En: 'Library code catches every exception without re-raising it; the caller learns nothing about the error. ' +
      'Catch specifically, report the error or re-raise with raise'),
    (De: 'Exception-Objekt nach raise zusätzlich freigegeben'; En: 'Exception object additionally freed after raise'),
    (De: '%s gehört nach dem Handler der RTL und wird dort freigegeben; eigenes Freigeben führt zur doppelten Freigabe';
     En: '%s belongs to the handler of the RTL after it and is freed there; freeing it yourself leads to a double ' +
      'free'),
    (De: '%s wird mit raise ausgelöst und gehört dann der RTL; zusätzliches Freigeben führt zur doppelten Freigabe';
     En: '%s is raised with raise and then belongs to the RTL; freeing it additionally leads to a double free'),
    (De: 'raise im Destruktor'; En: 'raise in the destructor'),
    (De: 'raise im Destruktor: inherited %s läuft nicht mehr, Felder bleiben liegen.';
     En: 'raise in the destructor: inherited %s no longer runs, fields are left behind.'),
    (De: 'raise im Destruktor: die Ausnahme verlässt %s, der Aufrufer erwartet eine Freigabe ohne Ausnahme.';
     En: 'raise in the destructor: the exception leaves %s, the caller expects freeing without an exception.'),
    (De: 'Allgemeiner Exception-Handler vor speziellem'; En: 'General exception handler before a specific one'),
    (De: 'on %s vor on %s verschieben'; En: 'Move on %s before on %s'),
    (De: 'Nie erreicht: %s wird schon in Zeile %d behandelt.'; En: 'Never reached: %s is already handled in line %d.'),
    (De: 'Nie erreicht: %s ist ein Nachfahr von %s, das schon in Zeile %d behandelt wird.';
     En: 'Never reached: %s is a descendant of %s, which is already handled in line %d.'),
    (De: 'raise E statt raise im Handler'; En: 'raise E instead of raise in the handler'),
    (De: 'raise %s; durch raise; ersetzen'; En: 'Replace raise %s; with raise;'),
    (De: 'raise %s löst das Objekt neu aus: Absprungstelle (ExceptAddr) und Aufrufliste zeigen danach auf diesen ' +
      'Handler statt auf den ursprünglichen Fehler; raise; wirft die Exception unverändert weiter.';
     En: 'raise %s raises the object again: the exception address (ExceptAddr) and the call stack then point to this ' +
      'handler instead of the original error; raise; re-raises the exception unchanged.'),
    (De: 'raise ohne Argument außerhalb eines except-Blocks'; En: 'raise without argument outside an except block'),
    (De: 'raise ohne Argument ist nur in einem except-Block erlaubt (wie E2145).';
     En: 'raise without argument is only allowed in an except block (like E2145).'),
    (De: 'Geerbter Konstruktor erst nach try'; En: 'Inherited constructor only after try'),
    (De: '%s vor try ziehen'; En: 'Move %s before try'),
    (De: 'try vor dem Aufruf des geerbten Konstruktors; Self ist noch nicht initialisiert (wie H2505).';
     En: 'try before the call of the inherited constructor; Self is not initialized yet (like H2505).'),
    (De: 'Neue Ausnahme verliert die gefangene'; En: 'New exception loses the caught one'),
    (De: 'Die neue Ausnahme verliert Klasse und Aufrufstapel von %s (%s). Exception.RaiseOuterException(…) ' +
      'verwenden, dann bleibt %s als InnerException erhalten, oder mit raise; weiterwerfen.';
     En: 'The new exception loses the class and call stack of %s (%s). Use Exception.RaiseOuterException(…), ' +
      'then %s is kept as InnerException, or re-raise with raise;.'),
    (De: ' Die neue Klasse Exception ist außerdem zu allgemein (generic-exception-raised).';
     En: ' The new class Exception is also too general (generic-exception-raised).'));

{$SCOPEDENUMS OFF}

type
  TTokens = TArray<TPascalToken>;
  /// <summary>Exception-Handler "on [Name:] Typ do Anweisung".</summary>
  THandler = record
    OnToken: Integer;
    DoToken: Integer;
    /// <summary>Name der Handler-Variablen; '' bei "on Typ do".</summary>
    Name: string;
    TypeName: string;
    /// <summary>Erstes und letztes Token der Anweisung hinter do.</summary>
    First: Integer;
    Last: Integer;
  end;

/// <summary>Bereich vom Token AFirst bis zum Token ALast.</summary>
function RangeOf(const ATokens: TTokens; AFirst, ALast: Integer): TTextRange;

/// <summary>Handler "on … do" in den Token ATokens.</summary>
function Handlers(const ATokens: TTokens): TArray<THandler>;

/// <summary>Liegt das Token ARaise in einer anonymen Methode innerhalb des Handlers? Eine, die davor schon mit end
/// abgeschlossen ist, zählt nicht.</summary>
function InAnonymousMethod(const ATokens: TTokens; const AHandler: THandler; ARaise: Integer): Boolean;

/// <summary>Packt das raise beim Token ARaise die Ausnahme eines Handlers aus AHandlers um (raise X.Create(…
/// E.Message …) ohne E selbst weiterzugeben, #3919)? AHandler ist dann der innerste solche Handler, AClass das
/// Token der neuen Klasse.</summary>
function RewrappedRaise(const ATokens: TTokens; const AHandlers: TArray<THandler>; ARaise: Integer;
  out AHandler: THandler; out AClass: Integer): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TokenCursor;

function RangeOf(const ATokens: TTokens; AFirst, ALast: Integer): TTextRange;
begin
  Result := TTextRange.Create(ATokens[AFirst].StartPos, ATokens[ALast].EndPos);
end;

function OpensBlock(const AToken: TPascalToken): Boolean;
begin
  Result := AToken.IsKeyword('begin') or AToken.IsKeyword('try') or AToken.IsKeyword('case') or
    AToken.IsKeyword('asm');
end;

/// <summary>Letztes Token der Anweisung ab AFirst: bis zum passenden end bzw. vor ; oder end.</summary>
function StatementEnd(const ATokens: TTokens; AFirst: Integer): Integer;
var
  mIndex, mDepth: Integer;
begin
  mDepth := 0;
  mIndex := AFirst;
  Result := AFirst;
  while mIndex <= High(ATokens) do
  begin
    if OpensBlock(ATokens[mIndex]) then
    begin
      Inc(mDepth);
    end
    else if ATokens[mIndex].IsKeyword('end') then
    begin
      if mDepth = 0 then
      begin
        Exit;
      end;
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit(mIndex);
      end;
    end
    else if (mDepth = 0) and (ATokens[mIndex].IsSymbol(';') or ATokens[mIndex].IsKeyword('else')) then
    begin
      Exit;
    end;
    if not IsTrivia(ATokens[mIndex]) then
    begin
      Result := mIndex;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Liest ab ANext den Typ eines Handlers (auch qualifiziert: System.SysUtils.Exception) bis zum do;
/// False, wenn dort kein Typ mit do steht.</summary>
function ReadHandlerType(const ATokens: TTokens; ANext: Integer; var AHandler: THandler): Boolean;
var
  mName: Integer;
begin
  Result := (ANext <= High(ATokens)) and (ATokens[ANext].Kind = TPascalTokenKind.Identifier);
  if not Result then
  begin
    Exit;
  end;
  AHandler.TypeName := ATokens[ANext].Text;
  AHandler.DoToken := NextCode(ATokens, ANext + 1);
  while (AHandler.DoToken < High(ATokens)) and ATokens[AHandler.DoToken].IsSymbol('.') do
  begin
    mName := NextCode(ATokens, AHandler.DoToken + 1);
    if mName > High(ATokens) then
    begin
      Exit(False);
    end;
    AHandler.TypeName := ATokens[mName].Text;
    AHandler.DoToken := NextCode(ATokens, mName + 1);
  end;
  Result := (AHandler.DoToken <= High(ATokens)) and ATokens[AHandler.DoToken].IsKeyword('do');
end;

/// <summary>Liest den Handler "on [Name :] Typ do Anweisung" ab dem Token AIndex (on); False, wenn dort keiner
/// steht.</summary>
function ReadHandler(const ATokens: TTokens; AIndex: Integer; out AHandler: THandler): Boolean;
var
  mNext, mColon: Integer;
begin
  AHandler := Default(THandler);
  AHandler.OnToken := AIndex;
  mNext := NextCode(ATokens, AIndex + 1);
  mColon := NextCode(ATokens, mNext + 1);
  Result := mColon <= High(ATokens);
  if Result and ATokens[mColon].IsSymbol(':') then
  begin
    AHandler.Name := ATokens[mNext].Text;
    mNext := NextCode(ATokens, mColon + 1);
  end;
  Result := Result and ReadHandlerType(ATokens, mNext, AHandler);
  if Result then
  begin
    AHandler.First := NextCode(ATokens, AHandler.DoToken + 1);
    Result := AHandler.First <= High(ATokens);
  end;
  if Result then
  begin
    AHandler.Last := StatementEnd(ATokens, AHandler.First);
  end;
end;

function Handlers(const ATokens: TTokens): TArray<THandler>;
var
  mIndex: Integer;
  mHandler: THandler;
begin
  Result := nil;
  for mIndex := 0 to High(ATokens) do
  begin
    // "on" ist kein reserviertes Wort; im except-Teil folgt Name : Typ do oder Typ do.
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(ATokens[mIndex].Text, 'on') and
      ReadHandler(ATokens, mIndex, mHandler) then
    begin
      Result := Result + [mHandler];
    end;
  end;
end;

/// <summary>Bezeichner, die einen Protokollaufruf verraten (Log, FLogger.Error, TLog.Write, OutputDebugString).
/// </summary>
function IsLogName(const AName: string): Boolean;
begin
  // Groß-/Kleinschreibung zählt beim Wortanfang: LogError, TLog ja, Login, Dialog nein.
  Result := SameText(AName, 'Log') or (StartsStr('Log', AName) and (Length(AName) > 3) and
    CharInSet(AName[4], ['A'..'Z', '_'])) or EndsStr('Log', AName) or ContainsText(AName, 'Logger') or
    SameText(AName, 'OutputDebugString');
end;

/// <summary>Steht hinter dem Token AIndex ein Punkt? False auch am Ende des Texts.</summary>
function BeforeDot(const ATokens: TTokens; AIndex: Integer): Boolean;
var
  mNext: Integer;
begin
  mNext := NextCode(ATokens, AIndex + 1);
  Result := (mNext <= High(ATokens)) and ATokens[mNext].IsSymbol('.');
end;

/// <summary>Gibt der Handler seine Ausnahme bewusst weiter oder protokolliert er: RaiseOuterException,
/// ThrowOuterException, E ohne Punkt (an eine Routine, an die neue Ausnahme, raise E) oder ein Protokollaufruf?
/// </summary>
function KeepsException(const ATokens: TTokens; const AHandler: THandler): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := AHandler.First to AHandler.Last do
  begin
    if ATokens[mIndex].Kind <> TPascalTokenKind.Identifier then
    begin
      Continue;
    end;
    if MatchText(ATokens[mIndex].Text, ['RaiseOuterException', 'ThrowOuterException']) or
      IsLogName(ATokens[mIndex].Text) or (SameText(ATokens[mIndex].Text, AHandler.Name) and
      not AfterDot(ATokens, mIndex) and not BeforeDot(ATokens, mIndex)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>raise [Einheit.]Klasse.Create…(…): Token der Klasse und der öffnenden Klammer; False ohne.</summary>
function ReadCreate(const ATokens: TTokens; ARaise: Integer; out AClass, AOpen: Integer): Boolean;
var
  mName, mNext: Integer;
begin
  Result := False;
  AClass := -1;
  AOpen := -1;
  mName := NextCode(ATokens, ARaise + 1);
  while (mName <= High(ATokens)) and (ATokens[mName].Kind = TPascalTokenKind.Identifier) do
  begin
    mNext := NextCode(ATokens, mName + 1);
    if mNext > High(ATokens) then
    begin
      Exit;
    end;
    if StartsText('Create', ATokens[mName].Text) and (AClass >= 0) then
    begin
      AOpen := mNext;
      Exit(ATokens[mNext].IsSymbol('('));
    end;
    if not ATokens[mNext].IsSymbol('.') then
    begin
      Exit;
    end;
    AClass := mName;
    mName := NextCode(ATokens, mNext + 1);
  end;
end;

/// <summary>Liest das Argument ab AOpen (öffnende Klammer) E.Message oder E.ToString?</summary>
function ReadsMessage(const ATokens: TTokens; AOpen: Integer; const AName: string): Boolean;
var
  mIndex, mDepth, mMember: Integer;
begin
  mDepth := 0;
  mIndex := AOpen;
  while mIndex <= High(ATokens) do
  begin
    if ATokens[mIndex].IsSymbol('(') or ATokens[mIndex].IsSymbol('[') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mIndex].IsSymbol(')') or ATokens[mIndex].IsSymbol(']') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit(False);
      end;
    end
    else if SameText(ATokens[mIndex].Text, AName) and (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) then
    begin
      mMember := NextCode(ATokens, NextCode(ATokens, mIndex + 1) + 1);
      if BeforeDot(ATokens, mIndex) and (mMember <= High(ATokens)) and
        MatchText(ATokens[mMember].Text, ['Message', 'ToString']) then
      begin
        Exit(True);
      end;
    end;
    Inc(mIndex);
  end;
  Result := False;
end;

/// <summary>Beginnt am Token AIndex eine Routine mit Rumpf? Nicht bei einem Verfahrenstyp (F: procedure,
/// reference to function, T = function).</summary>
function StartsRoutine(const ATokens: TTokens; AIndex: Integer): Boolean;
var
  mBefore: Integer;
begin
  Result := ATokens[AIndex].IsKeyword('procedure') or ATokens[AIndex].IsKeyword('function');
  mBefore := PreviousCode(ATokens, AIndex);
  if Result and (mBefore >= 0) then
  begin
    Result := not (ATokens[mBefore].IsSymbol(':') or ATokens[mBefore].IsSymbol('=') or
      ATokens[mBefore].IsKeyword('to'));
  end;
end;

/// <summary>Letztes Token der Routine, die am Token AFirst beginnt: das end ihres Rumpfs, hinter ihren eigenen lokalen
/// Routinen; ohne Rumpf das letzte Token des Texts.</summary>
function RoutineEnd(const ATokens: TTokens; AFirst: Integer): Integer;
var
  mIndex: Integer;
begin
  mIndex := AFirst + 1;
  while mIndex <= High(ATokens) do
  begin
    if ATokens[mIndex].IsKeyword('begin') or ATokens[mIndex].IsKeyword('asm') then
    begin
      Exit(StatementEnd(ATokens, mIndex));
    end;
    if StartsRoutine(ATokens, mIndex) then
    begin
      mIndex := RoutineEnd(ATokens, mIndex);
    end;
    Inc(mIndex);
  end;
  Result := High(ATokens);
end;

function InAnonymousMethod(const ATokens: TTokens; const AHandler: THandler; ARaise: Integer): Boolean;
var
  mPosition: Integer;
begin
  mPosition := AHandler.First;
  while mPosition <= ARaise do
  begin
    if StartsRoutine(ATokens, mPosition) then
    begin
      mPosition := RoutineEnd(ATokens, mPosition);
      if mPosition >= ARaise then
      begin
        Exit(True);
      end;
    end;
    Inc(mPosition);
  end;
  Result := False;
end;

function RewrappedRaise(const ATokens: TTokens; const AHandlers: TArray<THandler>; ARaise: Integer;
  out AHandler: THandler; out AClass: Integer): Boolean;
var
  mHandler: THandler;
  mOpen: Integer;
begin
  Result := False;
  AHandler := Default(THandler);
  if not ReadCreate(ATokens, ARaise, AClass, mOpen) then
  begin
    Exit;
  end;
  for mHandler in AHandlers do
  begin
    if (mHandler.Name = '') or (ARaise < mHandler.First) or (ARaise > mHandler.Last) or
      not ReadsMessage(ATokens, mOpen, mHandler.Name) or KeepsException(ATokens, mHandler) then
    begin
      Continue;
    end;
    // In einer anonymen Methode läuft das raise später, nicht im Handler.
    if not InAnonymousMethod(ATokens, mHandler, ARaise) then
    begin
      AHandler := mHandler;
    end;
  end;
  Result := AHandler.Name <> '';
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.Exceptions.Shared', cTexts);

end.
