/// <summary>Vertrag der gemeinsamen Rinne: eine Schicht mit Symbolen an Codezeilen und die Fläche, auf die sie
/// zeichnet.</summary>
/// <remarks>
/// Module setzen IAtlasGutterLayer um und stellen sie über ihren Scope bereit (#1455); TAtlasIdeGutterMarks fragt
/// alle Schichten ab, zeichnet und zeigt Tooltips. Gezeichnet wird über IAtlasGutterCanvas statt über eine Fläche
/// der VCL: Farben sind Zahlen wie TAtlasColor ($00BBGGRR), Maße Pixel des Editors. Die Fläche setzt Stift und
/// Pinsel je Aufruf selbst, die Schicht hinterlässt keinen Zustand. Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Editor.Contract.GutterLayer;

interface

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Editor.Contract;

{$SCOPEDENUMS ON}

type
  /// <summary>Füllung eines Kreises: ganz, linke Hälfte oder nur der Umriss.</summary>
  TAtlasGutterFill = (Full, LeftHalf, Hollow);

  /// <summary>Fläche für ein Symbol in der Rinne.</summary>
  IAtlasGutterCanvas = interface
    ['{5B0C8E0E-6D0B-4C2B-9C1C-0F3C6B1B7A52}']
    /// <summary>Farbe des Grunds, auf dem das Symbol steht.</summary>
    function Back: Cardinal;
    /// <summary>Rechteck ohne Rand.</summary>
    procedure Bar(const ARect: TRect; AColor: Cardinal);
    /// <summary>Kreis in ARect, Rand und Füllung in AColor.</summary>
    procedure Circle(const ARect: TRect; AColor: Cardinal; AFill: TAtlasGutterFill);
    /// <summary>Geschlossene Fläche durch APoints mit dünnem Rand.</summary>
    procedure Area(const APoints: TArray<TPoint>; AFill, ALine: Cardinal);
    /// <summary>Dünner Linienzug durch APoints; der letzte Punkt selbst bleibt frei.</summary>
    procedure Lines(const APoints: TArray<TPoint>; AColor: Cardinal);
    /// <summary>Bogen im Kreis ABox gegen den Uhrzeigersinn, von der Richtung AStart zur Richtung AEnd.</summary>
    procedure Curve(const ABox: TRect; const AStart, AEnd: TPoint; AColor: Cardinal; AWidth: Integer);
    /// <summary>Rechteck mit runden Ecken (ACorner Pixel) und dünnem Rand.</summary>
    procedure Badge(const ARect: TRect; ACorner: Integer; AFill, ALine: Cardinal);
    /// <summary>Fetter Text der Zeichenhöhe AHeight, mittig in ARect.</summary>
    procedure Caption(const ARect: TRect; const AText: string; AHeight: Integer; AColor: Cardinal);
  end;

  /// <summary>Eine Art von Markierung in der Rinne. Alle Aufrufe im Hauptthread; Ausnahmen fängt
  /// TAtlasIdeGutterMarks ab und meldet sie an Feature. Module stellen ihre Schichten über den Scope bereit
  /// (#1455).</summary>
  IAtlasGutterLayer = interface
    ['{786A046F-579E-44EA-AF15-1EBA159AF606}']
    /// <summary>Sicherung (#493): Fehler gehen an dieses Feature; ist es abgeschaltet, ruht die Schicht.</summary>
    function Feature: TAtlasFeature;
    /// <summary>Gezeichnetes Element für „Ausblenden“ (#628).</summary>
    function Element: TAtlasDrawnElement;
    /// <summary>Einstellung an.</summary>
    function Wanted: Boolean;
    /// <summary>Oberer Editor zeigt AFileName mit AText: neu verankern. AOpened: Datei ist gerade nach vorn
    /// gekommen (sonst nach einer Tipp-Pause, nur bei HasMarks).</summary>
    procedure Track(const AFileName, AText: string; AOpened: Boolean);
    /// <summary>Hat AFileName Markierungen (ohne IDE-Aufrufe, zum Zeichnen)?</summary>
    function HasMarks(const AFileName: string): Boolean;
    /// <summary>Markierung an ALine (0-basiert)? ALineText ist der Text der Zeile im Editor, sofern AHasText:
    /// Passt er nicht mehr zum Anker, wartet das Symbol auf die nächste Verankerung.</summary>
    function MarkAt(const AFileName: string; ALine: Integer; const ALineText: string;
      AHasText: Boolean): Boolean;
    /// <summary>Symbol im Feld AIcon zeichnen; ruft die Rinne direkt nach MarkAt.</summary>
    procedure PaintIcon(const ACanvas: IAtlasGutterCanvas; const AIcon: TRect);
    /// <summary>Überschrift und Text des Tooltips; False ohne Markierung.</summary>
    function TipText(const AFileName: string; ALine: Integer; out ATitle, AText: string): Boolean;
    /// <summary>Links unter dem Text des Tooltips; ohne Überschreiben keine.</summary>
    function TipLinks(const AFileName: string; ALine: Integer): TArray<string>;
    /// <summary>Klick auf Link Nummer AIndex (ab 0) des Tooltips an ALine.</summary>
    procedure OpenLink(const AFileName: string; ALine, AIndex: Integer);
    /// <summary>Codeausschnitt um ALine unter dem Text des Tooltips zeigen (#2560)? Ohne Überschreiben nein.
    /// </summary>
    function TipCode(const AFileName: string; ALine: Integer): Boolean;
  end;

implementation

end.
