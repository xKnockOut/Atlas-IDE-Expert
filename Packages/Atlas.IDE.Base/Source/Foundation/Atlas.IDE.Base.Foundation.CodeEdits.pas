unit Atlas.IDE.Base.Foundation.CodeEdits;

// Vertrag zwischen Base und den Editor-Funktionen (Modulregel 6, #2929): Änderungen des Servers am Code übernehmen
// (#397, #721). Base stellt IAtlasCodeEdits ab der Unit-Initialisierung bereit (TAtlasIdeWorkspaceEdit,
// TAtlasIdeRename); die Code-Aktionen der Editor-Funktionen schreiben darüber in Puffer, Designer und Platte,
// ohne Atlas.IDE.EditorServices.WorkspaceEdit einzubinden. Nur Interfaces und Records, kein Code.

interface

uses
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan;

type
  /// <summary>Ergebnis von IAtlasCodeEdits.Apply.</summary>
  TAtlasWorkspaceEditResult = record
    Files: Integer;
    Edits: Integer;
    /// <summary>Davon direkt auf die Platte geschrieben.</summary>
    Written: Integer;
    /// <summary>Leer bei Erfolg, sonst warum nichts geändert wurde.</summary>
    Error: string;
  end;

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
    /// <summary>Schickt ASession den aktuellen Text aller offenen, schon abgeglichenen Dateien und der im Designer
    /// offenen Formulare (#402).</summary>
    procedure SyncOpenBuffers(ASession: TLspSession);
    /// <summary>Vorschau von AEdit wie beim Umbenennen; True, wenn der Benutzer mit AApply übernimmt (leer: die
    /// übliche Beschriftung).</summary>
    function Confirm(const ATitle, AHint, AApply: string; const AEdit: TLspWorkspaceEdit): Boolean;
  end;

implementation

end.
