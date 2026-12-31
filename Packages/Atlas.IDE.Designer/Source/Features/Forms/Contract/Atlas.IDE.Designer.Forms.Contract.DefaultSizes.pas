/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.DefaultSizes: Datentypen und die Schnittstelle der Logik,
/// über die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.DefaultSizes (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.DefaultSizes;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasSizeKind = (Keep, Fixed, Text);
{$SCOPEDENUMS OFF}

  /// <summary>Feste Werte der Vorgabegrößen.</summary>
  TAtlasDefaultSizesConsts = record
  public const
    /// <summary>Wert für „Größe aus dem Text“ in der Liste.</summary>
    cTextValue = 'text';
  end;

  TAtlasSizeValue = record
    Kind: TAtlasSizeKind;
    Value: Integer;
    /// <summary>Wert, der unverändert bleibt.</summary>
    class function Keep: TAtlasSizeValue; static;
    /// <summary>Fester Wert AValue.</summary>
    class function Fixed(AValue: Integer): TAtlasSizeValue; static;
    /// <summary>Wert nach Text („text“).</summary>
    class function Text: TAtlasSizeValue; static;
    /// <summary>Wert als Text der Tabelle: Zahl, „text“ oder leer.</summary>
    function ToText: string;
  end;

  TAtlasSizeEntry = record
    ClassName: string;
    Width: TAtlasSizeValue;
    Height: TAtlasSizeValue;
    /// <summary>Eintrag der Tabelle für die Klasse AClassName mit Breite AWidth und Höhe AHeight.</summary>
    class function Create(const AClassName: string; const AWidth, AHeight: TAtlasSizeValue): TAtlasSizeEntry; static;
  end;

  /// <summary>Eine Komponente für die Lage: Rechteck, Sollgröße (-1 = bleibt) und Anker.</summary>
  TAtlasSizeItem = record
    Bounds: TRect;
    Width: Integer;
    Height: Integer;
    AnchorRight: Boolean;
    AnchorBottom: Boolean;
    /// <summary>Komponente mit Lage ABounds und den Sollmaßen AWidth und AHeight.</summary>
    class function Create(const ABounds: TRect; AWidth, AHeight: Integer; AAnchorRight,
      AAnchorBottom: Boolean): TAtlasSizeItem; static;
  end;

  /// <summary>Eine Komponente des Formulars für das Lernen.</summary>
  TAtlasSizeSample = record
    ClassName: string;
    Size: TSize;
    /// <summary>Beobachtete Größe AWidth × AHeight einer Komponente der Klasse AClassName.</summary>
    class function Create(const AClassName: string; AWidth, AHeight: Integer): TAtlasSizeSample; static;
  end;

  /// <summary>Logik von TAtlasDefaultSizes für das Hosting.</summary>
  IAtlasDefaultSizes = interface
    /// <summary>Tabelle aus dem Text; unbrauchbare Einträge fallen weg.</summary>
    ['{BC4A773C-A297-4BF2-8A25-E45706FF0E2B}']
    function Parse(const AText: string): TArray<TAtlasSizeEntry>;
    /// <summary>Tabelle AEntries als Text „Klasse=Breite,Höhe; …“.</summary>
    function ToText(const AEntries: TArray<TAtlasSizeEntry>): string;
    /// <summary>Eintrag für die Ahnenreihe AClassChain (die Klasse zuerst); False ohne.</summary>
    function Resolve(const AEntries: TArray<TAtlasSizeEntry>; const AClassChain: TArray<string>;
      out AEntry: TAtlasSizeEntry): Boolean;
    /// <summary>Sollwert: -1 bleibt; ATextSize für „text“ (-1 ohne Text).</summary>
    function Target(const AValue: TAtlasSizeValue; ATextSize: Integer): Integer;
    /// <summary>Neue Lage aller Komponenten eines Parents der Breite AParentWidth.</summary>
    function Layout(const AItems: TArray<TAtlasSizeItem>; AParentWidth: Integer): TArray<TRect>;
    /// <summary>Häufigste Größe je Klasse, Klassen in der Reihenfolge des ersten Auftretens.</summary>
    function Learn(const ASamples: TArray<TAtlasSizeSample>): TArray<TAtlasSizeEntry>;
  end;

implementation

uses
  System.SysUtils,
  System.Math;


{ TAtlasSizeValue }

class function TAtlasSizeValue.Keep: TAtlasSizeValue;
begin
  Result.Kind := TAtlasSizeKind.Keep;
  Result.Value := 0;
end;

class function TAtlasSizeValue.Fixed(AValue: Integer): TAtlasSizeValue;
begin
  Result.Kind := TAtlasSizeKind.Fixed;
  Result.Value := AValue;
end;

class function TAtlasSizeValue.Text: TAtlasSizeValue;
begin
  Result.Kind := TAtlasSizeKind.Text;
  Result.Value := 0;
end;

function TAtlasSizeValue.ToText: string;
begin
  case Kind of
    TAtlasSizeKind.Fixed:
      Result := IntToStr(Value);
    TAtlasSizeKind.Text:
      Result := TAtlasDefaultSizesConsts.cTextValue;
  else
    Result := '';
  end;
end;

{ TAtlasSizeEntry }

class function TAtlasSizeEntry.Create(const AClassName: string; const AWidth,
  AHeight: TAtlasSizeValue): TAtlasSizeEntry;
begin
  Result.ClassName := AClassName;
  Result.Width := AWidth;
  Result.Height := AHeight;
end;

{ TAtlasSizeItem }

class function TAtlasSizeItem.Create(const ABounds: TRect; AWidth, AHeight: Integer; AAnchorRight,
  AAnchorBottom: Boolean): TAtlasSizeItem;
begin
  Result.Bounds := ABounds;
  Result.Width := AWidth;
  Result.Height := AHeight;
  Result.AnchorRight := AAnchorRight;
  Result.AnchorBottom := AAnchorBottom;
end;

{ TAtlasSizeSample }

class function TAtlasSizeSample.Create(const AClassName: string; AWidth, AHeight: Integer): TAtlasSizeSample;
begin
  Result.ClassName := AClassName;
  Result.Size := TSize.Create(AWidth, AHeight);
end;

end.
