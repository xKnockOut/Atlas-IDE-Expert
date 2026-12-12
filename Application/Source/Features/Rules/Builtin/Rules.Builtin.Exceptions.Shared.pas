unit Rules.Builtin.Exceptions.Shared;

// Gemeinsame Teile der Regeln aus Rules.Builtin.Exceptions (#3096).

interface

uses
  Rules.Contract,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TExceptionsText = (GenericTitle, Generic, CatchAllTitle, CatchAll, FreedTitle, OwnedByHandler, OwnedByRtl,
    DestructorTitle, InheritedSkipped, LeavesDestructor, OrderTitle, MoveBefore, AlreadyHandled, AncestorHandled,
    ReraiseTitle, ReplaceRaise, Reraise, BareRaiseTitle, BareRaise, TryTitle, MoveBeforeTry, TryBeforeInherited);

const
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
     En: 'try before the call of the inherited constructor; Self is not initialized yet (like H2505).'));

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

function RangeOf(const ATokens: TTokens; AFirst, ALast: Integer): TTextRange;

function Handlers(const ATokens: TTokens): TArray<THandler>;

implementation

uses
  Rules.Registry,
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Rules.Builtin.Concurrency.ThreadExecute,
  Atlas.Common.Findings.Contract;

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
    AHandler.TypeName := ATokens[NextCode(ATokens, AHandler.DoToken + 1)].Text;
    AHandler.DoToken := NextCode(ATokens, NextCode(ATokens, AHandler.DoToken + 1) + 1);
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

end.
