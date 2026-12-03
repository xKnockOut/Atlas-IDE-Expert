unit Atlas.IDE.Designer.Forms.Hosting.LayoutLogic;

// Zugang des Hostings zur Logik des Features, Gruppe Layout (Anordnung und Maße; #3093): Die Shell setzt sie mit Use
// beim Anmelden des Moduls und nimmt sie beim Abmelden zurück (Modulregel 3). Das Hosting ruft die Logik nur über
// diese Schnittstellen auf, nie die Root-Units direkt. Nur im Hauptthread.

interface

uses
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Contract.ButtonBar,
  Atlas.IDE.Designer.Forms.Contract.Components,
  Atlas.IDE.Designer.Forms.Contract.DefaultSizes,
  Atlas.IDE.Designer.Forms.Contract.FitContainer,
  Atlas.IDE.Designer.Forms.Contract.FitText,
  Atlas.IDE.Designer.Forms.Contract.FormGrid,
  Atlas.IDE.Designer.Forms.Contract.Gaps,
  Atlas.IDE.Designer.Forms.Contract.GridSnap,
  Atlas.IDE.Designer.Forms.Contract.InsertSpace,
  Atlas.IDE.Designer.Forms.Contract.Layout,
  Atlas.IDE.Designer.Forms.Contract.LayoutLogic,
  Atlas.IDE.Designer.Forms.Contract.MultiResize,
  Atlas.IDE.Designer.Forms.Contract.Neighbours,
  Atlas.IDE.Designer.Forms.Contract.Reparent,
  Atlas.IDE.Designer.Forms.Contract.Scale;

type
  TAtlasLayoutLogic = class
  private class var
    FAnchorSuggest: IAtlasAnchorSuggest;
    FButtonBar: IAtlasButtonBar;
    FDefaultSizes: IAtlasDefaultSizes;
    FDesignerAlign: IAtlasDesignerAlign;
    FDesignerRowGroups: IAtlasDesignerRowGroups;
    FFitContainer: IAtlasFitContainer;
    FFitText: IAtlasFitText;
    FFormGrid: IAtlasFormGrid;
    FFormLayout: IAtlasFormLayout;
    FFormScale: IAtlasFormScale;
    FGaps: IAtlasGaps;
    FGridSnap: IAtlasGridSnap;
    FInsertSpace: IAtlasInsertSpace;
    FMultiResize: IAtlasMultiResize;
    FNeighbours: IAtlasNeighbours;
    FReparent: IAtlasReparent;
  public
    class procedure Use(const ALogic: TAtlasDesignerLayoutLogic); static;
    class property AnchorSuggest: IAtlasAnchorSuggest read FAnchorSuggest;
    class property ButtonBar: IAtlasButtonBar read FButtonBar;
    class property DefaultSizes: IAtlasDefaultSizes read FDefaultSizes;
    class property DesignerAlign: IAtlasDesignerAlign read FDesignerAlign;
    class property DesignerRowGroups: IAtlasDesignerRowGroups read FDesignerRowGroups;
    class property FitContainer: IAtlasFitContainer read FFitContainer;
    class property FitText: IAtlasFitText read FFitText;
    class property FormGrid: IAtlasFormGrid read FFormGrid;
    class property FormLayout: IAtlasFormLayout read FFormLayout;
    class property FormScale: IAtlasFormScale read FFormScale;
    class property Gaps: IAtlasGaps read FGaps;
    class property GridSnap: IAtlasGridSnap read FGridSnap;
    class property InsertSpace: IAtlasInsertSpace read FInsertSpace;
    class property MultiResize: IAtlasMultiResize read FMultiResize;
    class property Neighbours: IAtlasNeighbours read FNeighbours;
    class property Reparent: IAtlasReparent read FReparent;
  end;

implementation

{ TAtlasLayoutLogic }

class procedure TAtlasLayoutLogic.Use(const ALogic: TAtlasDesignerLayoutLogic);
begin
  FAnchorSuggest := ALogic.AnchorSuggest;
  FButtonBar := ALogic.ButtonBar;
  FDefaultSizes := ALogic.DefaultSizes;
  FDesignerAlign := ALogic.DesignerAlign;
  FDesignerRowGroups := ALogic.DesignerRowGroups;
  FFitContainer := ALogic.FitContainer;
  FFitText := ALogic.FitText;
  FFormGrid := ALogic.FormGrid;
  FFormLayout := ALogic.FormLayout;
  FFormScale := ALogic.FormScale;
  FGaps := ALogic.Gaps;
  FGridSnap := ALogic.GridSnap;
  FInsertSpace := ALogic.InsertSpace;
  FMultiResize := ALogic.MultiResize;
  FNeighbours := ALogic.Neighbours;
  FReparent := ALogic.Reparent;
end;

end.
