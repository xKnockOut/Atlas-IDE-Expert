/// <summary>Logik des Features für Dialoge, Fenster und Werkzeuge des Formular-Designers.</summary>
/// <remarks>
/// Das Hosting ruft die Logik nur über die Schnittstellen in Layout, Tool, Model und State auf, nie die Internals
/// direkt. Dialoge und Frames bekommen nur dieses Objekt: Sie kommen ohne Open Tools API aus und lassen sich so auch
/// außerhalb der IDE testen. Werkzeuge bekommen den Nachfahren TAtlasDesignerContext. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Logic;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.LayoutLogic,
  Atlas.IDE.Designer.Forms.Contract.ModelLogic,
  Atlas.IDE.Designer.Forms.Contract.StateLogic,
  Atlas.IDE.Designer.Forms.Contract.ToolLogic;

type
  /// <summary>Logik des Features in vier Gruppen.</summary>
  TAtlasDesignerLogicGroups = record
    /// <summary>Anordnung und Maße.</summary>
    Layout: TAtlasDesignerLayoutLogic;
    /// <summary>Werkzeuge der Leiste.</summary>
    Tool: TAtlasDesignerToolLogic;
    /// <summary>Formularmodell, Namen, Code und Suche.</summary>
    Model: TAtlasDesignerModelLogic;
    /// <summary>Gemerkte Zustände.</summary>
    State: TAtlasDesignerStateLogic;
  end;

  /// <summary>Zugang zur Logik des Features.</summary>
  TAtlasDesignerLogic = class
  private
    FGroups: TAtlasDesignerLogicGroups;
  public
    /// <summary>Zugang zu AGroups.</summary>
    constructor Create(const AGroups: TAtlasDesignerLogicGroups);
    /// <summary>Logik für Anordnung und Maße.</summary>
    property Layout: TAtlasDesignerLayoutLogic read FGroups.Layout;
    /// <summary>Logik der Werkzeuge der Leiste.</summary>
    property Tool: TAtlasDesignerToolLogic read FGroups.Tool;
    /// <summary>Logik für Formularmodell, Namen, Code und Suche.</summary>
    property Model: TAtlasDesignerModelLogic read FGroups.Model;
    /// <summary>Logik für gemerkte Zustände: Knöpfe, Desktop, Gruppen, Auswahlsätze, Rückgängig.</summary>
    property State: TAtlasDesignerStateLogic read FGroups.State;
  end;

implementation

{ TAtlasDesignerLogic }

constructor TAtlasDesignerLogic.Create(const AGroups: TAtlasDesignerLogicGroups);
begin
  inherited Create;
  FGroups := AGroups;
end;

end.
