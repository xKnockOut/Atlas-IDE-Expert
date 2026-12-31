/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.ExtractFrame: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasModelLogic (Atlas.IDE.Designer.Forms.Hosting.ModelLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.ExtractFrame;

interface

type
  TAtlasExtractOptions = record
    /// <summary>Namen der markierten Komponenten (direkt, nicht ihre Kinder).</summary>
    Names: TArray<string>;
    FrameClass: string;
    FrameUnit: string;
    InstanceName: string;
    MoveHandlers: Boolean;
    /// <summary>Genau ein Container markiert: seine Kinder werden zum Frame, er selbst entfällt.</summary>
    ContainerAsFrame: Boolean;
  end;

  TAtlasExtractResult = record
    FormDfm: string;
    FormUnit: string;
    FrameDfm: string;
    FrameUnit: string;
    /// <summary>Komponenten im Frame (auch Kinder).</summary>
    Moved: TArray<string>;
    MovedHandlers: TArray<string>;
    KeptHandlers: TArray<string>;
    /// <summary>Hinweise in der Vorschau; Platzhalter-Texte siehe TAtlasExtractNote.</summary>
    Notes: TArray<string>;
    /// <summary>Leer, wenn das Auslagern möglich ist; sonst der Grund.</summary>
    Error: string;
  end;

  /// <summary>Kennungen der Hinweise und Fehler in Notes und Error („Kennung|Argument“); die Texte setzt die
  /// Oberfläche ein.</summary>
  TAtlasExtractNote = record
  public const
    cKept = 'kept';
    cFormField = 'formField';
    cContainerProps = 'containerProps';
    cErrNothing = 'nothing';
    cErrParents = 'parents';
    cErrNotFound = 'notFound';
    cErrClass = 'class';
    cErrName = 'name';
  end;

  /// <summary>Logik von TAtlasExtractFrame für das Hosting.</summary>
  IAtlasExtractFrame = interface
    ['{6DB242EC-660D-48A7-B966-BA51D62B154D}']
    /// <summary>Alle Änderungen für AOptions; AFormClass ist die Klasse des Formulars (TfrmKunden).</summary>
    function Run(const AFormDfm, AFormUnit, AFormClass: string; const AOptions: TAtlasExtractOptions)
      : TAtlasExtractResult;
    /// <summary>Vorschlag für den Frame-Namen aus der ersten Komponente (pnlAdresse → Adresse).</summary>
    function Suggest(const AName: string; out AFrameClass, AFrameUnit, AInstance: string): Boolean;
  end;

implementation

end.
