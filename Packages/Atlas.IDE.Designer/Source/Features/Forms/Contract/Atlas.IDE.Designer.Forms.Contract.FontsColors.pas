/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.FontsColors: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.FontsColors (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.FontsColors;

interface

type
  TAtlasFontPart = (Name, Size, Style, Color);

  TAtlasFontParts = set of TAtlasFontPart;

  TAtlasFontKey = record
    Name: string;
    Size: Integer;
    Style: Integer;
    Color: string;
    /// <summary>Schrift aus Name AName, Größe ASize in Punkt, Stil AStyle als Bitmaske und Farbe AColor.</summary>
    class function Create(const AName: string; ASize, AStyle: Integer; const AColor: string): TAtlasFontKey; static;
    /// <summary>Stimmt die Schrift in allen Teilen mit AOther überein?</summary>
    function Same(const AOther: TAtlasFontKey): Boolean;
    /// <summary>Gleich in den Teilen AParts?</summary>
    function SameIn(const AOther: TAtlasFontKey; AParts: TAtlasFontParts): Boolean;
  end;

  TAtlasFontUse = record
    Component: string;
    ParentName: string;
    Font: TAtlasFontKey;
    ParentFont: Boolean;
    Color: string;
    ParentColor: Boolean;
    /// <summary>Komponente hat eine Eigenschaft Color (sonst zählt nur die Schrift).</summary>
    HasColor: Boolean;
  end;

  TAtlasFontRow = record
    Font: TAtlasFontKey;
    Own: TArray<string>;
    Inherits: TArray<string>;
    IsFormFont: Boolean;
    Outlier: Boolean;
  end;

  TAtlasColorRow = record
    Color: string;
    Components: TArray<string>;
    Outlier: Boolean;
  end;

  /// <summary>Ersetzungsregel: Schriften, die in Match From gleichen, bekommen die Teile Parts von Target.</summary>
  TAtlasFontRule = record
    From: TAtlasFontKey;
    Target: TAtlasFontKey;
    Match: TAtlasFontParts;
    Parts: TAtlasFontParts;
    /// <summary>Regel: Schriften wie AFrom (verglichen in AMatch) erhalten die Teile AParts von ATarget.</summary>
    class function Create(const AFrom, ATarget: TAtlasFontKey; AMatch, AParts: TAtlasFontParts): TAtlasFontRule; static;
  end;

  TAtlasFontChange = record
    Component: string;
    Font: TAtlasFontKey;
    /// <summary>Statt der Schrift wieder ParentFont = True setzen.</summary>
    ToParent: Boolean;
  end;

  TAtlasColorChange = record
    Component: string;
    Color: string;
    ToParent: Boolean;
  end;

  /// <summary>Logik von TAtlasFontsColors für das Hosting.</summary>
  IAtlasFontsColors = interface
    /// <summary>Je Schrift eine Zeile mit den Komponenten, die sie setzen oder erben; die Schrift des Formulars
    /// AFormName ist markiert.</summary>
    ['{A9A56045-1ADF-478A-B0D4-16953E78D2F8}']
    function FontRows(const AUses: TArray<TAtlasFontUse>; const AFormName: string): TArray<TAtlasFontRow>;
    /// <summary>Je Farbe eine Zeile mit den Komponenten, die sie verwenden; Farben in AIgnore fallen weg.</summary>
    function ColorRows(const AUses: TArray<TAtlasFontUse>; const AIgnore: string): TArray<TAtlasColorRow>;
    /// <summary>Schriften nach ARule ersetzen; AOnly leer = alle.</summary>
    function FontPlan(const AUses: TArray<TAtlasFontUse>; const ARule: TAtlasFontRule; ARestoreParent: Boolean;
      const AOnly: TArray<string>): TArray<TAtlasFontChange>;
    /// <summary>Color = AFrom durch ATarget ersetzen; AOnly leer = alle.</summary>
    function ColorPlan(const AUses: TArray<TAtlasFontUse>; const AFrom, ATarget: string;
      ARestoreParent: Boolean; const AOnly: TArray<string>): TArray<TAtlasColorChange>;
    /// <summary>Font.Height zur Größe in Punkt bei APixelsPerInch.</summary>
    function HeightOf(ASize, APixelsPerInch: Integer): Integer;
    /// <summary>Zeilentext einer Schrift, z. B. „Segoe UI 9 fett“; AStyleNames in Bitreihenfolge.</summary>
    function FontText(const AFont: TAtlasFontKey; const AStyleNames: array of string): string;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasFontKey }

class function TAtlasFontKey.Create(const AName: string; ASize, AStyle: Integer; const AColor: string): TAtlasFontKey;
begin
  Result.Name := AName;
  Result.Size := ASize;
  Result.Style := AStyle;
  Result.Color := AColor;
end;

function TAtlasFontKey.Same(const AOther: TAtlasFontKey): Boolean;
begin
  Result := SameIn(AOther, [TAtlasFontPart.Name, TAtlasFontPart.Size, TAtlasFontPart.Style, TAtlasFontPart.Color]);
end;

function TAtlasFontKey.SameIn(const AOther: TAtlasFontKey; AParts: TAtlasFontParts): Boolean;
begin
  Result := not ((TAtlasFontPart.Name in AParts) and not SameText(Name, AOther.Name)) and
    not ((TAtlasFontPart.Size in AParts) and (Size <> AOther.Size)) and
    not ((TAtlasFontPart.Style in AParts) and (Style <> AOther.Style)) and
    not ((TAtlasFontPart.Color in AParts) and not SameText(Color, AOther.Color));
end;

{ TAtlasFontRule }

class function TAtlasFontRule.Create(const AFrom, ATarget: TAtlasFontKey;
  AMatch, AParts: TAtlasFontParts): TAtlasFontRule;
begin
  Result.From := AFrom;
  Result.Target := ATarget;
  Result.Match := AMatch;
  Result.Parts := AParts;
end;

end.
