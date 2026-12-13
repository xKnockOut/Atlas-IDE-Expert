unit Editing.NestedRoutines;

// Lokale Routine und Methode ineinander umwandeln (#663):
//   In private Methode umwandeln (auf dem Kopf einer lokalen Routine in einer
//     Methode): Der Rumpf wandert hinter die äußere Methode als TKlasse.Name,
//     die Deklaration in den private-Abschnitt der Klasse (legt ihn an, wenn
//     er fehlt). Variablen, Konstanten und Parameter der äußeren Routine, die
//     die lokale nutzt, werden Parameter: var, wenn sie geschrieben werden
//     (auch als var-Argument), const bei reinem Lesen von Strings, Records
//     und Interfaces, sonst ohne Modifizierer. Untypisierte Konstanten
//     wandern als Konstanten mit. Die Aufrufe bekommen die neuen Argumente,
//     ein vergebener Name bekommt eine Nummer.
//   Aus Routine herauslösen: dasselbe für eine lokale Routine einer freien
//     Routine; sie steht danach vor ihr in der Unit.
//   Als lokale Routine einbetten (auf einer privaten Methode mit genau einem
//     Aufruf, und zwar im Rumpf einer anderen Methode derselben Klasse; nicht
//     virtual, dynamic, override, abstract, message, overload, nicht als
//     Ereignis oder Methodenzeiger benutzt): Der Rumpf wird lokale Routine des
//     Aufrufers, die Deklaration verschwindet aus der Klasse.
//   In lokale Routine umwandeln: dasselbe für eine freie Routine der
//     Implementierung, die nicht im interface steht.
//   Mit „durchgereichte Parameter entfernen“ fallen Parameter weg, denen der
//     Aufruf nur eine Variable oder einen Parameter des Aufrufers übergibt;
//     der Rumpf nutzt dann diese direkt.
// Nicht angeboten wird, wenn sich die Bedeutung eines Namens ändern könnte:
// die lokale Routine nutzt Result, eine andere lokale Routine oder einen
// lokalen Typ der äußeren, enthält with, fängt einen künftigen var-Parameter
// in einer anonymen Methode ein oder wird anders als aufgerufen benutzt; beim
// Einbetten verdeckt ein Name des Aufrufers einen Namen des Rumpfs. Liegt die
// lokale Routine in einer anderen lokalen Routine, gibt es statt der Aktion
// einen Hinweis. Jede Aktion ist ein Rückgängig-Schritt und trägt eine
// Vorschau mit der neuen Signatur und der Zahl der geänderten Aufrufe.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.FlowSignatures,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.CodeActions.Contract;

type
  /// <summary>Ist der Typ ATypeName an AOffset ein Record oder Interface (dann const beim reinen Lesen)?</summary>
  TConstTypeFunc = reference to function(const ATypeName: string; AOffset: Integer): Boolean;

  TNestedRoutineLookup = record
    ConstType: TConstTypeFunc;
    /// <summary>Art der Argumente bekannter Aufrufe (var-Argumente schreiben).</summary>
    Flow: TFlowSignatureLookup;
    /// <summary>Ohne Namensauflösung: Aufrufe aus der Datei, Records und Interfaces unbekannt.</summary>
    class function FromTree(ATree: TSyntaxTree): TNestedRoutineLookup; static;
    /// <summary>Typen über AResolver für ATree der Datei AFileName (Baum festhalten, solange gebraucht).</summary>
    class function FromResolver(AResolver: TNameResolver; ATree: TSyntaxTree;
      const AFileName: string): TNestedRoutineLookup; static;
  end;

  /// <summary>Wo und womit eine Umwandlung arbeitet: Quelltext, Baum, Cursorstelle, Typauskunft und Stil.
  /// </summary>
  TNestedRoutineRequest = record
    Text: string;
    Tree: TSyntaxTree;
    Position: TTextPosition;
    Lookup: TNestedRoutineLookup;
    Style: TFormatStyle;
    class function Create(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
      const ALookup: TNestedRoutineLookup; const AStyle: TFormatStyle): TNestedRoutineRequest; static;
  end;

  TNestedRoutines = class
  public
    class function ToMethodTitle: string; static;
    class function ToUnitRoutineTitle: string; static;
    class function EmbedMethodTitle: string; static;
    class function EmbedRoutineTitle: string; static;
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
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Editing.NestedRoutines.Shared,
  Editing.NestedRoutines.Extraction,
  Editing.NestedRoutines.Embedding;

{ TNestedRoutines }

class function TNestedRoutines.ToMethodTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.ConvertToPrivateMethod].Text;
end;

class function TNestedRoutines.ToUnitRoutineTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.ExtractFromRoutine].Text;
end;

class function TNestedRoutines.EmbedMethodTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.EmbedAsLocalRoutine].Text;
end;

class function TNestedRoutines.EmbedRoutineTitle: string;
begin
  Result := cTexts[TNestedRoutinesText.ConvertToLocalRoutine].Text;
end;

class function TNestedRoutines.PassThroughSuffix: string;
begin
  Result := cTexts[TNestedRoutinesText.RemovePassedThroughParameters].Text;
end;

{ TNestedRoutineLookup }

class function TNestedRoutineLookup.FromTree(ATree: TSyntaxTree): TNestedRoutineLookup;
begin
  Result.ConstType := nil;
  Result.Flow := nil;
  if (ATree <> nil) and (ATree.Root <> nil) then
  begin
    Result.Flow := TFlowSignatures.FromTree(ATree.Root);
  end;
end;

class function TNestedRoutineLookup.FromResolver(AResolver: TNameResolver; ATree: TSyntaxTree;
  const AFileName: string): TNestedRoutineLookup;
var
  mFileName: string;
begin
  Result := FromTree(ATree);
  mFileName := AFileName;
  Result.ConstType :=
    function(const ATypeName: string; AOffset: Integer): Boolean
    var
      Resolved: TResolvedSymbol;
      Base: string;
    begin
      Base := ATypeName;
      if Pos('<', Base) > 0 then
      begin
        Base := Copy(Base, 1, Pos('<', Base) - 1);
      end;
      Resolved := AResolver.ResolveChain(ATree, mFileName, Trim(Base).Split(['.']), AOffset);
      Result := Resolved.Found and Resolved.IsType and (Resolved.SymbolKind in [TIndexSymbolKind.RecordType,
        TIndexSymbolKind.ObjectType, TIndexSymbolKind.InterfaceType]);
    end;
end;

{ TNestedRoutineRequest }

class function TNestedRoutineRequest.Create(const AText: string; ATree: TSyntaxTree; const APosition: TTextPosition;
  const ALookup: TNestedRoutineLookup; const AStyle: TFormatStyle): TNestedRoutineRequest;
begin
  Result.Text := AText;
  Result.Tree := ATree;
  Result.Position := APosition;
  Result.Lookup := ALookup;
  Result.Style := AStyle;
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
