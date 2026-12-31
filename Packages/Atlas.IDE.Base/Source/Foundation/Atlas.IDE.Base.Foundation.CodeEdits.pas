/// <summary>Vertrag zwischen Base und den Editor-Funktionen: Änderungen des Servers am Code übernehmen.</summary>
/// <remarks>
/// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): Änderungen des Servers am Code übernehmen
/// (#397, #721). Base stellt IAtlasCodeEdits ab der Unit-Initialisierung bereit (TAtlasIdeWorkspaceEdit,
/// TAtlasIdeRename); die Code-Aktionen der Editor-Funktionen schreiben darüber in Puffer, Designer und Platte,
/// ohne Atlas.ToolsApi.CodeEdits.WorkspaceEdit einzubinden. Wer den Stand davor braucht (lokaler Verlauf, #4005),
/// stellt IAtlasCodeEditsListener bereit. Nur Interfaces und Records, kein Code.</remarks>
unit Atlas.IDE.Base.Foundation.CodeEdits;

interface

uses
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Ergebnis von IAtlasCodeEdits.Apply (Atlas.Plugin.Editor.Contract).</summary>
  TAtlasWorkspaceEditResult = Atlas.Plugin.Editor.Contract.TAtlasWorkspaceEditResult;

  /// <summary>Stellt Base bereit: Änderungen am Code übernehmen. Nur im Hauptthread.</summary>
  IAtlasCodeEdits = interface
    ['{35326B7C-FCDC-4F7B-B41A-432B31D3E193}']
    /// <summary>Wendet AEdit an. APolicy: nicht geöffnete Dateien im Editor öffnen oder auf die Platte schreiben.
    /// AAction: Name der Aktion im Änderungsprotokoll (#721).</summary>
    function Apply(const AEdit: TLspWorkspaceEdit; APolicy: TAtlasUnopenedPolicy;
      const AAction: string): TAtlasWorkspaceEditResult;
    /// <summary>Aktueller Text: offener Puffer, offenes Formular (Stand des Designers), sonst die Datei auf der
    /// Platte; '' wenn sie fehlt (#400).</summary>
    function CurrentText(const AFileName: string): string;
    /// <summary>Schickt der laufenden Sitzung den aktuellen Text aller offenen, schon abgeglichenen Dateien und der
    /// im Designer offenen Formulare (#402); ohne Sitzung nichts.</summary>
    procedure SyncOpenBuffers;
    /// <summary>Vorschau von AEdit wie beim Umbenennen; True, wenn der Benutzer mit AApply übernimmt (leer: die
    /// übliche Beschriftung).</summary>
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

  /// <summary>Stellt ein Modul oder Base bereit: hört zu, bevor Atlas Code ändert. Im Hauptthread; der Umbau wartet auf
  /// die Rückkehr, also nur die Daten merken und den Rest im Hintergrund tun. Ein Fehler hält den Umbau nicht auf und
  /// steht im Protokoll.</summary>
  IAtlasCodeEditsListener = interface
    ['{C1E0B4D7-52A3-4F86-9B1D-7F0C6E2A8D35}']
    /// <summary>Gleich ändert Atlas die Dateien AFiles, noch ist keine geändert. AAction: Name der Aktion wie im
    /// Änderungsprotokoll. Before jeder Datei ist der Stand, den der Umbau ersetzt, auch der Text eines
    /// ungespeicherten Puffers; Project und Undone sagen hier nichts Weiteres. Scheitert der Umbau danach mittendrin,
    /// bleiben spätere Dateien unverändert.</summary>
    procedure BeforeCodeEdits(const AAction: string; const AFiles: TArray<TAtlasFileChange>);
  end;

implementation

end.
