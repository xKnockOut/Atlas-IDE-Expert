unit Atlas.IDE.Designer.Forms.Contract.DefaultSizes;

// Vertrag zu Atlas.IDE.Designer.Forms.DefaultSizes (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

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
    class function Keep: TAtlasSizeValue; static;
    class function Fixed(AValue: Integer): TAtlasSizeValue; static;
    class function Text: TAtlasSizeValue; static;
    function ToText: string;
  end;

  TAtlasSizeEntry = record
    ClassName: string;
    Width: TAtlasSizeValue;
    Height: TAtlasSizeValue;
    class function Create(const AClassName: string; const AWidth, AHeight: TAtlasSizeValue): TAtlasSizeEntry; static;
  end;

  /// <summary>Eine Komponente für die Lage: Rechteck, Sollgröße (-1 = bleibt) und Anker.</summary>
  TAtlasSizeItem = record
    Bounds: TRect;
    Width: Integer;
    Height: Integer;
    AnchorRight: Boolean;
    AnchorBottom: Boolean;
    class function Create(const ABounds: TRect; AWidth, AHeight: Integer; AAnchorRight,
      AAnchorBottom: Boolean): TAtlasSizeItem; static;
  end;

  /// <summary>Eine Komponente des Formulars für das Lernen.</summary>
  TAtlasSizeSample = record
    ClassName: string;
    Size: TSize;
    class function Create(const AClassName: string; AWidth, AHeight: Integer): TAtlasSizeSample; static;
  end;

  /// <summary>Logik von TAtlasDefaultSizes für das Hosting.</summary>
  IAtlasDefaultSizes = interface
    ['{BC4A773C-A297-4BF2-8A25-E45706FF0E2B}']
    function Parse(const AText: string): TArray<TAtlasSizeEntry>;
    function ToText(const AEntries: TArray<TAtlasSizeEntry>): string;
    function Resolve(const AEntries: TArray<TAtlasSizeEntry>; const AClassChain: TArray<string>;
      out AEntry: TAtlasSizeEntry): Boolean;
    function Target(const AValue: TAtlasSizeValue; ATextSize: Integer): Integer;
    function Layout(const AItems: TArray<TAtlasSizeItem>; AParentWidth: Integer): TArray<TRect>;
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
