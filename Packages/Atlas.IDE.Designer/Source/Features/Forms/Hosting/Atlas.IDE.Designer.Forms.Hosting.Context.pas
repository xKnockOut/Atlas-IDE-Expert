/// <summary>Was die Werkzeuge des Formular-Designers von außen brauchen.</summary>
/// <remarks>
/// Ein Objekt je Anmeldung des Moduls: Die Komposition legt es vor den Werkzeugen an, gibt es nach ihnen frei und
/// reicht es der Leiste und den Befehlen; von dort geht es im Konstruktor weiter. Statische Routinen bekommen es als
/// Parameter. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.Context;

interface

uses
  Atlas.IDE.Designer.Forms.Hosting.Logic,
  Atlas.IDE.Designer.Forms.Hosting.Services,
  Atlas.IDE.Designer.Forms.Hosting.Surface;

type
  /// <summary>Logik des Features, dazu Dienste von Base und Zugang zum Designer der IDE.</summary>
  TAtlasDesignerContext = class(TAtlasDesignerLogic)
  private
    FServices: TAtlasFormsServices;
    FSurfaces: TAtlasIdeDesignSurfaces;
  public
    /// <summary>ALogic: Logik des Features; AServices: Dienste von Base; ASurfaceFactory legt Surfaces an. Dienste und
    /// Fabrik dürfen fehlen.</summary>
    constructor Create(const ALogic: TAtlasDesignerLogicGroups; const AServices: TAtlasDesignerServices;
      const ASurfaceFactory: TAtlasIdeDesignSurfaceFactory);
    destructor Destroy; override;
    /// <summary>Dienste von Base.</summary>
    property Services: TAtlasFormsServices read FServices;
    /// <summary>Surfaces des Formular-Designers.</summary>
    property Surfaces: TAtlasIdeDesignSurfaces read FSurfaces;
  end;

implementation

{ TAtlasDesignerContext }

constructor TAtlasDesignerContext.Create(const ALogic: TAtlasDesignerLogicGroups;
  const AServices: TAtlasDesignerServices; const ASurfaceFactory: TAtlasIdeDesignSurfaceFactory);
begin
  inherited Create(ALogic);
  FServices := TAtlasFormsServices.Create(AServices);
  FSurfaces := TAtlasIdeDesignSurfaces.Create(ASurfaceFactory);
end;

destructor TAtlasDesignerContext.Destroy;
begin
  FSurfaces.Free;
  FServices.Free;
  inherited Destroy;
end;

end.
