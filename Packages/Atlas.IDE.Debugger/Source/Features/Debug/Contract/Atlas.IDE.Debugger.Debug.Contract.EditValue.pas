/// <summary>„Werte ändern“ beim Debuggen als Vertrag: Art und Prüfung der Eingabe, Stelle und gemerkte
/// Änderungen.</summary>
/// <remarks>
/// Werte ändern beim Debuggen (#868) als Vertrag zwischen Logik und Hosting (#3093): Art und Prüfung einer Eingabe,
/// Stelle des Werts, gemerkte Änderungen (IAtlasEditChanges). Umgesetzt in Atlas.IDE.Debugger.Debug.Internals.EditValue und
/// .EditValueFlow; das Hosting erreicht diese Logik über TAtlasDebugEditValueLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.EditValue;

interface

const
  /// <summary>Befehl des Servers für Typ und Art der Eingabe.</summary>
  cAtlasEditValueCommand = 'atlas.server.valueEdit';
  /// <summary>Ids der Aktionen im Debug-Hover.</summary>
  cAtlasEditAction = 868;
  cAtlasEditToggleAction = 8681;
  cAtlasEditUndoAction = 8682;

type
  {$SCOPEDENUMS ON}
  TAtlasEditKind = (Other, Integer_, Float, Boolean_, Char_, String_, Enum, Set_, Color);
  /// <summary>Warum eine Eingabe nicht übernommen wird.</summary>
  TAtlasEditProblem = (None, Empty, NotInteger, OutOfRange, NotFloat, NotBoolean, NotChar, UnknownValue, ReadOnly);
  {$SCOPEDENUMS OFF}

  TAtlasEditInfo = record
    Expression: string;
    TypeName: string;
    Kind: TAtlasEditKind;
    /// <summary>Werte bei Aufzählung und Menge, in Deklarationsreihenfolge.</summary>
    Values: TArray<string>;
    /// <summary>„TModus.“ bei {$SCOPEDENUMS ON}; '' sonst.</summary>
    Prefix: string;
    /// <summary>Grenzen einer Ganzzahl als Text; '' ohne.</summary>
    Low: string;
    High: string;
    /// <summary>Schreibmethode einer Eigenschaft; '' ohne (Feld oder Variable).</summary>
    Setter: string;
    ReadOnly: Boolean;
    /// <summary>Ohne Antwort des Servers: freie Eingabe.</summary>
    class function Plain(const AExpression: string): TAtlasEditInfo; static;
  end;

  TAtlasEditCheck = record
    Problem: TAtlasEditProblem;
    /// <summary>Zum Text des Problems: der unbekannte Wert bzw. „0..255“.</summary>
    Detail: string;
    /// <summary>Text für IOTAThread.Modify.</summary>
    Value: string;
    /// <summary>Ist die Eingabe gültig (kein Fehlertext)?</summary>
    function Ok: Boolean;
  end;

  TAtlasEditChange = record
    FileName: string;
    Line: Integer;
    Expression: string;
    OldValue: string;
    NewValue: string;
  end;

  TAtlasEditChangeList = TArray<TAtlasEditChange>;

  /// <summary>Stelle des Werts: Datei, Zeile (1-basiert), Ausdruck und angezeigter Wert. Direct: neuer Wert ohne
  /// Dialog (Umschalten, Rückgängig); Undoing: Rückgängig, die Änderung wird danach vergessen.</summary>
  TAtlasEditPlace = record
    FileName: string;
    Line: Integer;
    Expression: string;
    Value: string;
    Direct: string;
    Undoing: Boolean;
  end;

  /// <summary>Geänderte Werte seit dem Halt; der nächste Schritt leert die Liste.</summary>
  IAtlasEditChanges = interface
    ['{A88C4CD3-0EB6-4C29-B68F-27163E8D9FD8}']
    /// <summary>Merkt die Änderung; bei wiederholter Änderung bleibt der erste alte Wert.</summary>
    procedure Add(const AChange: TAtlasEditChange);
    /// <summary>Gemerkte Änderung von AExpression in AFileName; False ohne.</summary>
    function Find(const AFileName, AExpression: string; out AChange: TAtlasEditChange): Boolean;
    /// <summary>Vergisst die Änderung von AExpression in AFileName; ohne sie nichts.</summary>
    procedure Remove(const AFileName, AExpression: string);
    /// <summary>Vergisst alle gemerkten Änderungen.</summary>
    procedure Clear;
    /// <summary>Anzahl der gemerkten Änderungen.</summary>
    function Count: Integer;
    /// <summary>Alle gemerkten Änderungen (zum Zeichnen).</summary>
    function Items: TAtlasEditChangeList;
  end;

  /// <summary>Argumente des Befehls als JSON: [uri, line (ab 0), expression].</summary>
  TAtlasEditArguments = reference to function(const AUri: string; ALine: Integer; const AExpression: string): string;
  /// <summary>Antwort des Servers; bei leerem oder kaputtem Text Plain(AExpression).</summary>
  TAtlasEditReadAnswer = reference to function(const AText, AExpression: string): TAtlasEditInfo;
  /// <summary>Eingabe AInput für AInfo prüfen und umsetzen.</summary>
  TAtlasEditCheckOf = reference to function(const AInfo: TAtlasEditInfo; const AInput: string): TAtlasEditCheck;
  /// <summary>Namen einer Menge wie „[mdAuto,mdHand]“ (auch mit Präfix); leer bei „[]“.</summary>
  TAtlasEditSetItems = reference to function(const AValue: string): TArray<string>;
  /// <summary>„[TModus.a, TModus.b]“ aus den Namen.</summary>
  TAtlasEditSetText = reference to function(const AInfo: TAtlasEditInfo; const ANames: TArray<string>): string;
  /// <summary>True ↔ False; False bei einem anderen Wert.</summary>
  TAtlasEditToggled = reference to function(const AValue: string; out ANew: string): Boolean;
  /// <summary>Farbe aus „$000000FF“, „255“ oder „#FF0000“ (RGB); False sonst.</summary>
  TAtlasEditColorOf = reference to function(const AValue: string; out AColor: Integer): Boolean;
  /// <summary>„$00BBGGRR“.</summary>
  TAtlasEditColorText = reference to function(AColor: Integer): string;
  /// <summary>Aufruf des Setters für AValue: „K.SetBetrag(150)“ zu „K.Betrag“; '' ohne Setter.</summary>
  TAtlasEditSetterCall = reference to function(const AInfo: TAtlasEditInfo; const AValue: string): string;
  /// <summary>Gehört die Aktion AAction zu „Werte ändern“?</summary>
  TAtlasEditOwnAction = reference to function(AAction: Integer): Boolean;
  /// <summary>Zählt die Antwort zur Anfrage ARequest noch: keine neuere (ACurrent), Prozess steht (AStopped)?
  /// </summary>
  TAtlasEditCurrent = reference to function(ARequest, ACurrent: Integer; AStopped: Boolean): Boolean;
  /// <summary>Zu setzender Text: ANew; bei Umschalten und Rückgängig (ADirect) wie der Dialog umgesetzt, wenn die
  /// Prüfung ACheck gelingt.</summary>
  TAtlasEditFinal = reference to function(const ADirect, ANew: string; const ACheck: TAtlasEditCheck): string;
  /// <summary>Gesetzt wird ohne Dialog (ADirect) nicht, wenn die Prüfung ACheck den Wert als nur lesbar ablehnt.
  /// </summary>
  TAtlasEditRefused = reference to function(const ADirect: string; const ACheck: TAtlasEditCheck): Boolean;
  /// <summary>APlace für „Rückgängig“ aus der gemerkten Änderung AChange: alter Wert als Direct.</summary>
  TAtlasEditApplyUndo = reference to procedure(var APlace: TAtlasEditPlace; const AChange: TAtlasEditChange);
  /// <summary>Gemerkte Änderung: ANew bzw. der Wert, den der Debugger nach dem Ändern meldet (AOutcome).</summary>
  TAtlasEditChangeOf = reference to function(const APlace: TAtlasEditPlace; const ANew,
    AOutcome: string): TAtlasEditChange;
  /// <summary>Neue, leere Liste der Änderungen.</summary>
  TAtlasEditChangesFactory = reference to function: IAtlasEditChanges;

  /// <summary>Logik von „Werte ändern“ für das Hosting.</summary>
  TAtlasDebugEditValueLogic = record
    Arguments: TAtlasEditArguments;
    ReadAnswerText: TAtlasEditReadAnswer;
    Check: TAtlasEditCheckOf;
    SetItems: TAtlasEditSetItems;
    SetText: TAtlasEditSetText;
    Toggled: TAtlasEditToggled;
    ColorOf: TAtlasEditColorOf;
    ColorText: TAtlasEditColorText;
    SetterCall: TAtlasEditSetterCall;
    OwnAction: TAtlasEditOwnAction;
    Current: TAtlasEditCurrent;
    Final: TAtlasEditFinal;
    Refused: TAtlasEditRefused;
    ApplyUndo: TAtlasEditApplyUndo;
    ChangeOf: TAtlasEditChangeOf;
    NewChanges: TAtlasEditChangesFactory;
  end;

implementation

{ TAtlasEditInfo }

class function TAtlasEditInfo.Plain(const AExpression: string): TAtlasEditInfo;
begin
  Result := Default(TAtlasEditInfo);
  Result.Expression := AExpression;
  Result.Kind := TAtlasEditKind.Other;
end;

{ TAtlasEditCheck }

function TAtlasEditCheck.Ok: Boolean;
begin
  Result := Problem = TAtlasEditProblem.None;
end;

end.
