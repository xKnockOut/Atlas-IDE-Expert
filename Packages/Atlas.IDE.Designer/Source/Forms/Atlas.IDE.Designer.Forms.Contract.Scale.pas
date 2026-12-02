unit Atlas.IDE.Designer.Forms.Contract.Scale;

// Vertrag zu Atlas.IDE.Designer.Forms.Scale (#3093): Datentypen und die Schnittstelle der Logik, über die das Hosting
// des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge TAtlasLayoutLogic,
// TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Layout;

type
  /// <summary>Text eines Steuerelements für die Prüfung auf abgeschnittene Beschriftungen.</summary>
  TAtlasScaleText = record
    /// <summary>Caption bzw. Einträge (Zeilen mit LF getrennt); leer = nichts zu prüfen.</summary>
    Text: string;
    FontName: string;
    /// <summary>Schrifthöhe in Pixeln der DFM wie TFont.Height (negativ = Zeichenhöhe).</summary>
    FontHeight: Integer;
    Bold: Boolean;
    Italic: Boolean;
    /// <summary>Platz neben dem Text (Kästchen, Pfeil, Glyph, Innenabstand) in Pixeln der DFM.</summary>
    Extra: Integer;
    /// <summary>Breite folgt dem Text (AutoSize eines Labels).</summary>
    AutoSize: Boolean;
    WordWrap: Boolean;
  end;

  /// <summary>Breite einer Zeile in der Schrift von AText bei APpi.</summary>
  TAtlasTextWidth = reference to function(const AText: TAtlasScaleText; const ALine: string; APpi: Integer): Integer;

  TAtlasScaleSetup = record
    /// <summary>PixelsPerInch der DFM.</summary>
    DesignPpi: Integer;
    /// <summary>Gewählte Skalierung als PPI (96 = 100 %).</summary>
    Ppi: Integer;
    Scaled: Boolean;
    /// <summary>Client des Formulars in Pixeln der DFM.</summary>
    Client: TSize;
    /// <summary>Rahmen und Titel (ganze Größe minus Client) in Pixeln der DFM.</summary>
    Frame: TSize;
    /// <summary>Bildschirm in physischen Pixeln; 0 = kein Limit.</summary>
    Screen: TSize;
    /// <summary>Verlängerung der Texte in Prozent; 0 = Original.</summary>
    LongFactor: Integer;
  end;

  TAtlasScaleView = record
    /// <summary>Knoten mit skalierten Werten (Pixel bei der gewählten Skalierung).</summary>
    Nodes: TArray<TAtlasLayoutNode>;
    Bounds: TArray<TRect>;
    Client: TSize;
    /// <summary>Gezeigter Text je Knoten (verlängert, ohne „&amp;“); leer ohne Text.</summary>
    Texts: TArray<string>;
    Findings: TArray<TAtlasLayoutFinding>;
    /// <summary>Nutzbarer Client auf dem Bildschirm (ohne Rahmen und Taskleiste); 0 = kein Limit.</summary>
    Usable: TSize;
  end;

  /// <summary>Konstanten von TAtlasFormScale, die auch das Hosting braucht.</summary>
  TAtlasFormScaleConsts = record
  public const
    cBasePpi = 96;
  end;

  /// <summary>Logik von TAtlasFormScale für das Hosting.</summary>
  IAtlasFormScale = interface
    ['{A9B3FD55-5ED6-4C61-A44B-B1D3852AFF86}']
    function Value(AValue, ADesignPpi, APpi: Integer): Integer;
    function ParseLevels(const AText: string): TArray<Integer>;
    function View(const ANodes: TArray<TAtlasLayoutNode>; const ATexts: TArray<TAtlasScaleText>;
      const ASetup: TAtlasScaleSetup; const AWidth: TAtlasTextWidth): TAtlasScaleView;
  end;

implementation

end.
