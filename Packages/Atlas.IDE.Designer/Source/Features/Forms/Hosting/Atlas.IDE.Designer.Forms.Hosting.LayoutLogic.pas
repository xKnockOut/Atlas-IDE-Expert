/// <summary>Zugang des Hostings zur Logik des Features, Gruppe Layout.</summary>
/// <remarks>
/// Zugang des Hostings zur Logik des Features, Gruppe Layout (Anordnung und Maße; #3093): Die Shell setzt sie mit Use
/// beim Anmelden des Moduls und nimmt sie beim Abmelden zurück (Modulregel 3). Das Hosting ruft die Logik nur über
/// diese Schnittstellen auf, nie die Root-Units direkt. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.LayoutLogic;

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
    /// <summary>Übernimmt die Logik ALogic.</summary>
    class procedure Use(const ALogic: TAtlasDesignerLayoutLogic); static;
    /// <summary>Logik AnchorSuggest (IAtlasAnchorSuggest); gesetzt mit Use.</summary>
    class property AnchorSuggest: IAtlasAnchorSuggest read FAnchorSuggest;
    /// <summary>Logik ButtonBar (IAtlasButtonBar); gesetzt mit Use.</summary>
    class property ButtonBar: IAtlasButtonBar read FButtonBar;
    /// <summary>Logik DefaultSizes (IAtlasDefaultSizes); gesetzt mit Use.</summary>
    class property DefaultSizes: IAtlasDefaultSizes read FDefaultSizes;
    /// <summary>Logik DesignerAlign (IAtlasDesignerAlign); gesetzt mit Use.</summary>
    class property DesignerAlign: IAtlasDesignerAlign read FDesignerAlign;
    /// <summary>Logik DesignerRowGroups (IAtlasDesignerRowGroups); gesetzt mit Use.</summary>
    class property DesignerRowGroups: IAtlasDesignerRowGroups read FDesignerRowGroups;
    /// <summary>Logik FitContainer (IAtlasFitContainer); gesetzt mit Use.</summary>
    class property FitContainer: IAtlasFitContainer read FFitContainer;
    /// <summary>Logik FitText (IAtlasFitText); gesetzt mit Use.</summary>
    class property FitText: IAtlasFitText read FFitText;
    /// <summary>Logik FormGrid (IAtlasFormGrid); gesetzt mit Use.</summary>
    class property FormGrid: IAtlasFormGrid read FFormGrid;
    /// <summary>Logik FormLayout (IAtlasFormLayout); gesetzt mit Use.</summary>
    class property FormLayout: IAtlasFormLayout read FFormLayout;
    /// <summary>Logik FormScale (IAtlasFormScale); gesetzt mit Use.</summary>
    class property FormScale: IAtlasFormScale read FFormScale;
    /// <summary>Logik Gaps (IAtlasGaps); gesetzt mit Use.</summary>
    class property Gaps: IAtlasGaps read FGaps;
    /// <summary>Logik GridSnap (IAtlasGridSnap); gesetzt mit Use.</summary>
    class property GridSnap: IAtlasGridSnap read FGridSnap;
    /// <summary>Logik InsertSpace (IAtlasInsertSpace); gesetzt mit Use.</summary>
    class property InsertSpace: IAtlasInsertSpace read FInsertSpace;
    /// <summary>Logik MultiResize (IAtlasMultiResize); gesetzt mit Use.</summary>
    class property MultiResize: IAtlasMultiResize read FMultiResize;
    /// <summary>Logik Neighbours (IAtlasNeighbours); gesetzt mit Use.</summary>
    class property Neighbours: IAtlasNeighbours read FNeighbours;
    /// <summary>Logik Reparent (IAtlasReparent); gesetzt mit Use.</summary>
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
