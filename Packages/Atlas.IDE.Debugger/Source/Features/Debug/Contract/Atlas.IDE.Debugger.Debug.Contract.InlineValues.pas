/// <summary>Inline-Werte beim Halt als Vertrag: Zustand und Anzeige eines Werts, Auswertungsschritt und
/// Logik.</summary>
/// <remarks>
/// Werte im Quelltext beim Halt (Inline-Werte) als Vertrag zwischen Logik und Hosting (#3093): Zustand und Anzeige
/// eines Werts, Schritt der Auswertung und IAtlasInlineValues. Umgesetzt in Atlas.IDE.Debugger.Debug.Internals.InlineValues und
/// .InlineValuesFlow; das Hosting erreicht diese Logik über TAtlasDebugInlineValuesLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.InlineValues;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Hover.Contract.DebugValue;

type
  {$SCOPEDENUMS ON}
  TAtlasInlineValueState = (Pending, Ready, Failed, Unavailable);
  /// <summary>Nach einem Wert: weiter, auf den verzögerten warten oder alles verworfen.</summary>
  TAtlasInlineStep = (Next, Wait, Dropped);
  {$SCOPEDENUMS OFF}

  TAtlasInlineValueItem = record
    Name: string;
    /// <summary>Darstellung (lesbar, gekürzt); '' solange Pending.</summary>
    Text: string;
    State: TAtlasInlineValueState;
    /// <summary>Anders als beim letzten Halt in derselben Routine.</summary>
    Changed: Boolean;
    /// <summary>„Name = Wert“.</summary>
    function Caption: string;
  end;

  TAtlasInlineValueItems = TArray<TAtlasInlineValueItem>;

  /// <summary>Bezeichner und Werte eines Halts.</summary>
  IAtlasInlineValues = interface
    ['{FAA9413A-E675-42B1-9BA9-6798A4CF2263}']
    /// <summary>Neuer Halt in AFileName an AStoppedLine (0-basiert); AContext unterscheidet Routinen (Datei und
    /// Routine), nur dort zählen Änderungen. APerLine: höchstens so viele Werte je Zeile.</summary>
    procedure Start(const AFileName, AContext: string; AStoppedLine: Integer; const ARefs: TAtlasInlineValueRefs;
      APerLine: Integer);
    /// <summary>Halt vorbei: Werte vergessen; die fertigen bleiben für die Hervorhebung gemerkt.</summary>
    procedure Clear;
    /// <summary>Alles vergessen, auch die gemerkten Werte (Ende der Sitzung).</summary>
    procedure Reset;
    /// <summary>Nächster Name ohne Wert in der Reihenfolge der Auswertung; False, wenn alle da sind.</summary>
    function NextPending(out AName: string): Boolean;
    /// <summary>„Kein Zugriff“ zeigen (#840): AText statt des Werts, wenn der Fehlertext als solcher erkannt
    /// wird (bekannte Texte und APatterns); AText = '' blendet solche Namen wie andere Fehler aus.</summary>
    procedure SetUnavailable(const AText: string; const APatterns: TArray<string>);
    /// <summary>Wert für AName; AOk = False: der Debugger kennt ihn nicht (wird nicht angezeigt, außer bei
    /// „kein Zugriff“ mit SetUnavailable).</summary>
    procedure Put(const AName, ARaw: string; AOk: Boolean);
    /// <summary>Deklarierter Typ von AName laut Server; '' ohne (für die Zusammenfassung von Objekten, #3110).
    /// </summary>
    function TypeNameOf(const AName: string): string;
    /// <summary>Werte der Zeile ALine (0-basiert) in AFileName, in der Reihenfolge im Text; nur fertige und
    /// „kein Zugriff“.</summary>
    function Line(const AFileName: string; ALine: Integer): TAtlasInlineValueItems;
    /// <summary>Gibt es Bezeichner für den Halt?</summary>
    function Active: Boolean;
    /// <summary>Lesezugriff für FileName.</summary>
    function GetFileName: string;
    /// <summary>Lesezugriff für StoppedLine.</summary>
    function GetStoppedLine: Integer;
    /// <summary>Datei des Halts.</summary>
    property FileName: string read GetFileName;
    /// <summary>Zeile des Halts (0-basiert).</summary>
    property StoppedLine: Integer read GetStoppedLine;
  end;

  /// <summary>Neue, leere Werte.</summary>
  TAtlasInlineValuesFactory = reference to function: IAtlasInlineValues;
  /// <summary>Darf AName ausgewertet werden? Nur schlichte Bezeichner, keine reservierten Wörter.</summary>
  TAtlasInlineNameTest = reference to function(const AName: string): Boolean;
  /// <summary>Schritt nach einem ausgewerteten Wert; ohne Zustand steht kein Prozess mehr (Dropped).</summary>
  TAtlasInlineStepOf = reference to function(AState: TAtlasDebugValueState): TAtlasInlineStep;
  /// <summary>Verzögerter Wert seit AElapsedMs ausstehend, mindestens ATimeoutMs: ohne ihn weiter.</summary>
  TAtlasInlineDeferredExpired = reference to function(AElapsedMs: UInt64; ATimeoutMs: Integer): Boolean;
  /// <summary>Alles ausgewertet: kein verzögerter Wert offen und keiner mehr in der Reihe.</summary>
  TAtlasInlineSliceDone = reference to function(const ADeferredName: string; AHasPending: Boolean): Boolean;
  /// <summary>Kennung der Routine des Halts für die gemerkten Werte.</summary>
  TAtlasInlineContextOf = reference to function(const AFileName, ARoutine: string): string;
  /// <summary>Name der Routine aus der Kopfzeile AHeader eines Rahmens der IDE.</summary>
  TAtlasInlineRoutineOf = reference to function(const AHeader: string): string;
  /// <summary>Editorspalte (1-basiert) zum Zeichenindex (0-basiert) in ALine; Tabs aufgelöst.</summary>
  TAtlasInlineColumnOf = reference to function(const ALine: string; ACharacter, ATabWidth: Integer): Integer;
  /// <summary>Entspricht die Zeile im Editor AEditor der abgeglichenen AStored?</summary>
  TAtlasInlineSameLine = reference to function(const AEditor, AStored: string; ATabWidth: Integer): Boolean;

  /// <summary>Logik der Inline-Werte für das Hosting.</summary>
  TAtlasDebugInlineValuesLogic = record
    NewValues: TAtlasInlineValuesFactory;
    IsPlainIdentifier: TAtlasInlineNameTest;
    StepOf: TAtlasInlineStepOf;
    DeferredExpired: TAtlasInlineDeferredExpired;
    SliceDone: TAtlasInlineSliceDone;
    ContextOf: TAtlasInlineContextOf;
    RoutineOf: TAtlasInlineRoutineOf;
    ColumnOf: TAtlasInlineColumnOf;
    SameLine: TAtlasInlineSameLine;
  end;

implementation

{ TAtlasInlineValueItem }

function TAtlasInlineValueItem.Caption: string;
begin
  Result := Name + ' = ' + Text;
end;

end.
