/// <summary>Lokale Routine und Methode ineinander umwandeln: herauslösen als private Methode bzw. freie Routine und
/// zurück einbetten.</summary>
/// <remarks>
/// Lokale Routine und Methode ineinander umwandeln (#663):
///   In private Methode umwandeln (auf dem Kopf einer lokalen Routine in einer
///     Methode): Der Rumpf wandert hinter die äußere Methode als TKlasse.Name,
///     die Deklaration in den private-Abschnitt der Klasse (legt ihn an, wenn
///     er fehlt). Variablen, Konstanten und Parameter der äußeren Routine, die
///     die lokale nutzt, werden Parameter: var, wenn sie geschrieben werden
///     (auch als var-Argument), const bei reinem Lesen von Strings, Records
///     und Interfaces, sonst ohne Modifizierer. Untypisierte Konstanten
///     wandern als Konstanten mit. Die Aufrufe bekommen die neuen Argumente,
///     ein vergebener Name bekommt eine Nummer.
///   Aus Routine herauslösen: dasselbe für eine lokale Routine einer freien
///     Routine; sie steht danach vor ihr in der Unit.
///   Als lokale Routine einbetten (auf einer privaten Methode mit genau einem
///     Aufruf, und zwar im Rumpf einer anderen Methode derselben Klasse; nicht
///     virtual, dynamic, override, abstract, message, overload, nicht als
///     Ereignis oder Methodenzeiger benutzt): Der Rumpf wird lokale Routine des
///     Aufrufers, die Deklaration verschwindet aus der Klasse.
///   In lokale Routine umwandeln: dasselbe für eine freie Routine der
///     Implementierung, die nicht im interface steht.
///   Mit „durchgereichte Parameter entfernen“ fallen Parameter weg, denen der
///     Aufruf nur eine Variable oder einen Parameter des Aufrufers übergibt;
///     der Rumpf nutzt dann diese direkt.
/// Nicht angeboten wird, wenn sich die Bedeutung eines Namens ändern könnte:
/// die lokale Routine nutzt Result, eine andere lokale Routine oder einen
/// lokalen Typ der äußeren, enthält with, fängt einen künftigen var-Parameter
/// in einer anonymen Methode ein oder wird anders als aufgerufen benutzt; beim
/// Einbetten verdeckt ein Name des Aufrufers einen Namen des Rumpfs. Liegt die
/// lokale Routine in einer anderen lokalen Routine, gibt es statt der Aktion
/// einen Hinweis. Jede Aktion ist ein Rückgängig-Schritt und trägt eine
/// Vorschau mit der neuen Signatur und der Zahl der geänderten Aufrufe.</remarks>
unit Editing.Internals.NestedRoutines;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.CodeActions.Contract,
  Editing.Internals.NestedRoutines.Shared;

type
  /// <summary>Weiterleitung auf Editing.Internals.NestedRoutines.Shared; Aufrufer kompilieren unverändert.</summary>
  TConstTypeFunc = Editing.Internals.NestedRoutines.Shared.TConstTypeFunc;
  TNestedRoutineLookup = Editing.Internals.NestedRoutines.Shared.TNestedRoutineLookup;
  TNestedRoutineRequest = Editing.Internals.NestedRoutines.Shared.TNestedRoutineRequest;

  TNestedRoutines = class
  public
    /// <summary>Titel der Aktion „In private Methode umwandeln“ in der Sprache der Oberfläche.</summary>
    class function ToMethodTitle: string; static;
    /// <summary>Titel der Aktion „Aus Routine herauslösen“ in der Sprache der Oberfläche.</summary>
    class function ToUnitRoutineTitle: string; static;
    /// <summary>Titel der Aktion, die eine private Methode als lokale Routine einbettet, in der Sprache der
    /// Oberfläche.</summary>
    class function EmbedMethodTitle: string; static;
    /// <summary>Titel der Aktion, die eine freie Routine in eine lokale Routine umwandelt, in der Sprache der
    /// Oberfläche.</summary>
    class function EmbedRoutineTitle: string; static;
    /// <summary>Zusatz zum Titel für die Variante, die durchgereichte Parameter entfernt, in der Sprache der
    /// Oberfläche.</summary>
    class function PassThroughSuffix: string; static;
    /// <summary>„In private Methode umwandeln“ bzw. „Aus Routine herauslösen“ für die lokale Routine, deren Kopf
    /// ARequest.Position enthält. Liegt sie in einer anderen lokalen Routine, ist AAction.Disabled der Hinweis.
    /// </summary>
    class function Extract(const ARequest: TNestedRoutineRequest; out AAction: TCodeAction): Boolean; overload;
      static;
    /// <summary>Wie oben; AReason nennt, warum es nicht geht.</summary>
    class function Extract(const ARequest: TNestedRoutineRequest; out AAction: TCodeAction;
      out AReason: string): Boolean; overload; static;
    /// <summary>„Als lokale Routine einbetten“ bzw. „In lokale Routine umwandeln“ für die Routine, deren Kopf
    /// (Implementierung oder Klassendeklaration) ARequest.Position enthält; mit ARemovePassThrough ohne die
    /// durchgereichten Parameter (False, wenn es keine gibt).</summary>
    class function Embed(const ARequest: TNestedRoutineRequest; ARemovePassThrough: Boolean;
      out AAction: TCodeAction): Boolean; overload; static;
    /// <summary>Wie oben; AReason nennt, warum es nicht geht.</summary>
    class function Embed(const ARequest: TNestedRoutineRequest; ARemovePassThrough: Boolean;
      out AAction: TCodeAction; out AReason: string): Boolean; overload; static;
    /// <summary>Alle passenden Aktionen an APosition.</summary>
    class function Actions(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      const ALookup: TNestedRoutineLookup; const AStyle: TFormatStyle): TArray<TCodeAction>; static;
  end;

implementation

uses
  Editing.Internals.NestedRoutines.Extraction,
  Editing.Internals.NestedRoutines.Embedding;

{ TNestedRoutines }

class function TNestedRoutines.ToMethodTitle: string;
begin
  Result := Editing.Internals.NestedRoutines.Shared.ToMethodTitle;
end;

class function TNestedRoutines.ToUnitRoutineTitle: string;
begin
  Result := Editing.Internals.NestedRoutines.Shared.ToUnitRoutineTitle;
end;

class function TNestedRoutines.EmbedMethodTitle: string;
begin
  Result := Editing.Internals.NestedRoutines.Shared.EmbedMethodTitle;
end;

class function TNestedRoutines.EmbedRoutineTitle: string;
begin
  Result := Editing.Internals.NestedRoutines.Shared.EmbedRoutineTitle;
end;

class function TNestedRoutines.PassThroughSuffix: string;
begin
  Result := Editing.Internals.NestedRoutines.Shared.PassThroughSuffix;
end;

{ TNestedRoutines }

class function TNestedRoutines.Extract(const ARequest: TNestedRoutineRequest; out AAction: TCodeAction): Boolean;
var
  mReason: string;
begin
  Result := ExtractCore(ARequest, AAction, mReason);
end;

class function TNestedRoutines.Extract(const ARequest: TNestedRoutineRequest; out AAction: TCodeAction;
  out AReason: string): Boolean;
begin
  Result := ExtractCore(ARequest, AAction, AReason);
end;

class function TNestedRoutines.Embed(const ARequest: TNestedRoutineRequest; ARemovePassThrough: Boolean;
  out AAction: TCodeAction): Boolean;
var
  mReason: string;
begin
  Result := EmbedCore(ARequest, ARemovePassThrough, AAction, mReason);
end;

class function TNestedRoutines.Embed(const ARequest: TNestedRoutineRequest; ARemovePassThrough: Boolean;
  out AAction: TCodeAction; out AReason: string): Boolean;
begin
  Result := EmbedCore(ARequest, ARemovePassThrough, AAction, AReason);
end;

class function TNestedRoutines.Actions(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  const ALookup: TNestedRoutineLookup; const AStyle: TFormatStyle): TArray<TCodeAction>;
var
  mRequest: TNestedRoutineRequest;
  mAction: TCodeAction;
begin
  Result := nil;
  mRequest := TNestedRoutineRequest.Create(AText, ATree, APosition, ALookup, AStyle);
  if Extract(mRequest, mAction) then
  begin
    Result := Result + [mAction];
  end;
  if Embed(mRequest, False, mAction) then
  begin
    Result := Result + [mAction];
    if Embed(mRequest, True, mAction) then
    begin
      Result := Result + [mAction];
    end;
  end;
end;

end.
