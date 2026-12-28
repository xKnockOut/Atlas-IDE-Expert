/// <summary>Einstellungen des Debuggers, gelesen in der Shell, die nur dieses Modul liest.</summary>
/// <remarks>
/// Felder, Grenzen und Registry-Namen an einer Stelle; die Vorgaben stehen im Schema.
/// </remarks>
unit Atlas.IDE.Debugger.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings;

type
  /// <summary>Einstellungen: Debugger, gelesen in der Shell.</summary>
  TAtlasDebuggerShellValues = record
    /// <summary>Haltepunkte, die nicht greifen werden (#577, debug.checkBreakpoints): Vor dem Start einer
    /// Debug-Sitzung meldet Atlas Haltepunkte auf Zeilen ohne Code, in inaktiven Zweigen, unter {$D-} und in Units
    /// anderer Projekte der Gruppe, mit Verschieben auf die nächste Codezeile; dazu der Befehl „Haltepunkte prüfen“.
    /// Aus = keine Prüfung, kein Befehl.</summary>
    DebugCheckBreakpoints: Boolean;
    /// <summary>Haltepunkte auf Methoden nach Name oder Muster (#855, debug.methodBreakpoints): Befehle
    /// „Haltepunkt auf Methoden …“ und „Haltepunktgruppen der Methoden …“, Gruppen mit „Mitwachsen“ beim Debug-Start.
    /// Aus = keine Befehle, kein Mitwachsen.</summary>
    DebugMethodBreakpoints: Boolean;
    /// <summary>Haltepunkt nur für ein Objekt (#857, debug.instanceBreakpoints): Befehle „Haltepunkt nur für dieses
    /// Objekt“ (Bedingung auf die Adresse von Self) und „Haltepunkt nur wenn …“ (Feldwert von Self) im Kontextmenü
    /// des Editors; vor dem nächsten Start die Frage zu Adressbedingungen der letzten Sitzung. Aus = keine Befehle,
    /// keine Frage.</summary>
    DebugInstanceBreakpoints: Boolean;
    /// <summary>Anhalten, wenn sich ein Feld ändert (#584, debug.dataBreakpoints): Befehl „Anhalten, wenn sich …
    /// ändert“ im Kontextmenü des Editors setzt im angehaltenen Programm einen Datenhaltepunkt auf das Feld unter der
    /// Schreibmarke; Atlas zeigt beim Halt alten und neuen Wert und entfernt seine Datenhaltepunkte am Ende der
    /// Sitzung. Aus = kein Befehl.</summary>
    DebugDataBreakpoints: Boolean;
    /// <summary>debug.deadlocks (#587): Befehl „Was wartet worauf?“: Wartepunkte aller Threads eines
    /// angehaltenen Programms und bekannte Muster von Verklemmungen im Ergebnisfenster.</summary>
    DebugDeadlocks: Boolean;
    /// <summary>debug.leakReport (#1875): Leckbericht am Ende einer Debug-Sitzung einsammeln (Meldungsfenster von
    /// ReportMemoryLeaksOnShutdown, FastMM-Logdatei) und im Fenster „Atlas-Lecks“ zeigen.</summary>
    DebugLeakReport: Boolean;
    /// <summary>debug.parallelStacks (#837): Fenster „Parallele Aufrufstapel“: die Stapel aller Threads beim Halt als
    /// Baum, gemeinsame Rahmen einmal mit der Zahl der Threads, wartende hervorgehoben.</summary>
    DebugParallelStacks: Boolean;
    /// <summary>debug.callStackWindow (#843): Fenster „Aufrufstapel“ des aktuellen Threads mit lesbaren Parametern,
    /// zugeklappten Bibliotheksrahmen, Suche, Kopieren und Vergleich mit dem letzten Halt.</summary>
    DebugCallStackWindow: Boolean;
    /// <summary>debug.threadsInSource (#852): beim Halt im Rand jeder Zeile, an der andere Threads stehen, ein
    /// Zeichen mit Anzahl; Threads markieren.</summary>
    DebugThreadsInSource: Boolean;
    /// <summary>debug.asyncOrigin (#859, experimentell): Herkunft von TThread.Queue, Synchronize und TTask merken und
    /// beim Halt in der eingereihten Methode zeigen.</summary>
    DebugAsyncOrigin: Boolean;
  end;

  /// <summary>Zugang zu TAtlasDebuggerShellValues.</summary>
  TAtlasDebuggerShellSettings = class(TAtlasModuleSettings<TAtlasDebuggerShellValues>)
  public
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasDebuggerShellValues; const AIo: TAtlasSettingsExchange); override;
  end;

implementation

{ TAtlasDebuggerShellSettings }

class procedure TAtlasDebuggerShellSettings.Exchange(
  var AValues: TAtlasDebuggerShellValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('DebugCheckBreakpoints', AValues.DebugCheckBreakpoints);
  AIo.Flag('DebugMethodBreakpoints', AValues.DebugMethodBreakpoints);
  AIo.Flag('DebugInstanceBreakpoints', AValues.DebugInstanceBreakpoints);
  AIo.Flag('DebugDataBreakpoints', AValues.DebugDataBreakpoints);
  AIo.Flag('DebugDeadlocks', AValues.DebugDeadlocks);
  AIo.Flag('DebugLeakReport', AValues.DebugLeakReport);
  AIo.Flag('DebugParallelStacks', AValues.DebugParallelStacks);
  AIo.Flag('DebugCallStackWindow', AValues.DebugCallStackWindow);
  AIo.Flag('DebugThreadsInSource', AValues.DebugThreadsInSource);
  AIo.Flag('DebugAsyncOrigin', AValues.DebugAsyncOrigin);
end;

end.
