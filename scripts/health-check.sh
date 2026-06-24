#!/bin/bash
# FOYA Website Health Check
# Checks: dead links, missing images, missing CSS, broken HTML refs
# Runs daily via cron, logs issues and auto-fixes where possible

WEBROOT="/var/www/foya"
LOG_FILE="$WEBROOT/../health-check.log"
FIX_LOG="$WEBROOT/../health-fixes.log"
NOW=$(date '+%Y-%m-%d %H:%M:%S')

echo "[$NOW] Starting health check..." >> "$LOG_FILE"

# Track issues
ISSUES=0
FIXED=0

# --- 1. Check all image references in HTML exist on disk ---
echo "[$NOW] Phase 1: Checking image references..." >> "$LOG_FILE"

# Build list of all images on disk
find "$WEBROOT/images" -type f \( -name '*.jpg' -o -name '*.jpeg' -o -name '*.png' -o -name '*.gif' -o -name '*.svg' -o -name '*.ico' -o -name '*.webp' \) | sed "s|$WEBROOT/||" > /tmp/foya_disk_images.txt

# Check all HTML files for broken image references
find "$WEBROOT" -name '*.html' | while read html; do
    rel_html=$(echo "$html" | sed "s|$WEBROOT/||")
    html_dir=$(dirname "$rel_html")
    
    # Extract image references (src and href)
    grep -oP '(?:src|href)\s*=\s*"([^"]*\.(?:jpg|jpeg|png|gif|svg|ico|webp))"' "$html" 2>/dev/null | grep -oP '"[^"]*"' | tr -d '"' | while read ref; do
        # Skip external URLs
        [[ "$ref" =~ ^https?:// ]] && continue
        [[ "$ref" =~ ^// ]] && continue
        [[ "$ref" =~ ^data: ]] && continue
        
        # Resolve to absolute
        if [[ "$ref" == /* ]]; then
            abs_ref="${ref:1}"  # remove leading /
        else
            abs_ref=$(realpath --relative-to="$WEBROOT" "$(realpath "$html_dir" 2>/dev/null)/$ref" 2>/dev/null)
        fi
        
        [[ -z "$abs_ref" ]] && continue
        
        # Strip query params
        abs_ref_clean="${abs_ref%%\?*}"
        
        if [ ! -f "$WEBROOT/$abs_ref_clean" ]; then
            # Check if .webp exists when .png is referenced or vice versa
            base_name="${abs_ref_clean%.*}"
            ext="${abs_ref_clean##*.}"
            
            FIXED_THIS=0
            if [ "$ext" = "webp" ] && [ -f "$WEBROOT/${base_name}.png" ]; then
                # Auto-fix: change .webp to .png in HTML
                old_ref_escaped=$(echo "$ref" | sed 's/[\/&]/\\&/g')
                new_ref="${ref%.webp}.png"
                new_ref_escaped=$(echo "$new_ref" | sed 's/[\/&]/\\&/g')
                sed -i "s|$old_ref_escaped|$new_ref_escaped|g" "$html"
                echo "[$NOW] FIX: $rel_html: $ref -> $new_ref (PNG fallback)" >> "$FIX_LOG"
                FIXED=$((FIXED + 1))
                FIXED_THIS=1
            elif [ "$ext" = "png" ] && [ -f "$WEBROOT/${base_name}.webp" ]; then
                old_ref_escaped=$(echo "$ref" | sed 's/[\/&]/\\&/g')
                new_ref="${ref%.png}.webp"
                new_ref_escaped=$(echo "$new_ref" | sed 's/[\/&]/\\&/g')
                sed -i "s|$old_ref_escaped|$new_ref_escaped|g" "$html"
                echo "[$NOW] FIX: $rel_html: $ref -> $new_ref (WebP fallback)" >> "$FIX_LOG"
                FIXED=$((FIXED + 1))
                FIXED_THIS=1
            fi
            
            if [ "$FIXED_THIS" -eq 0 ]; then
                echo "[$NOW] ERROR: $rel_html: MISSING IMAGE $abs_ref_clean (ref: $ref)" >> "$LOG_FILE"
                ISSUES=$((ISSUES + 1))
            fi
        fi
    done
done

# --- 2. Check HTML-to-HTML links ---
echo "[$NOW] Phase 2: Checking HTML internal links..." >> "$LOG_FILE"

find "$WEBROOT" -name '*.html' | while read html; do
    rel_html=$(echo "$html" | sed "s|$WEBROOT/||")
    html_dir=$(dirname "$rel_html")
    
    grep -oP 'href\s*=\s*"([^"]*\.html)"' "$html" 2>/dev/null | grep -oP '"[^"]*"' | tr -d '"' | while read ref; do
        [[ "$ref" =~ ^https?:// ]] && continue
        [[ "$ref" =~ ^// ]] && continue
        [[ "$ref" =~ ^# ]] && continue
        
        if [[ "$ref" == /* ]]; then
            abs_ref="${ref:1}"
        else
            # Handle ../ and ./
            abs_ref=$(realpath --relative-to="$WEBROOT" "$(realpath "$(dirname "$html")" 2>/dev/null)/$ref" 2>/dev/null)
        fi
        
        [[ -z "$abs_ref" ]] && continue
        abs_ref_clean="${abs_ref%%\?*}"
        
        if [ ! -f "$WEBROOT/$abs_ref_clean" ]; then
            echo "[$NOW] ERROR: $rel_html: BROKEN LINK -> $abs_ref_clean (ref: $ref)" >> "$LOG_FILE"
            ISSUES=$((ISSUES + 1))
        fi
    done
done

# --- 3. Check CSS/JS references ---
echo "[$NOW] Phase 3: Checking CSS/JS references..." >> "$LOG_FILE"

find "$WEBROOT" -name '*.html' | while read html; do
    rel_html=$(echo "$html" | sed "s|$WEBROOT/||")
    html_dir=$(dirname "$rel_html")
    
    grep -oP 'href\s*=\s*"([^"]*\.css[^"]*)"' "$html" 2>/dev/null | grep -oP '"[^"]*"' | tr -d '"' | while read ref; do
        ref_clean="${ref%%\?*}"
        abs_ref=$(realpath --relative-to="$WEBROOT" "$(realpath "$(dirname "$html")" 2>/dev/null)/$ref_clean" 2>/dev/null)
        [[ -z "$abs_ref" ]] && continue
        if [ ! -f "$WEBROOT/$abs_ref" ]; then
            echo "[$NOW] ERROR: $rel_html: MISSING CSS -> $ref (resolved: $abs_ref)" >> "$LOG_FILE"
            ISSUES=$((ISSUES + 1))
        fi
    done
    
    grep -oP 'src\s*=\s*"([^"]*\.js[^"]*)"' "$html" 2>/dev/null | grep -oP '"[^"]*"' | tr -d '"' | while read ref; do
        ref_clean="${ref%%\?*}"
        abs_ref=$(realpath --relative-to="$WEBROOT" "$(realpath "$(dirname "$html")" 2>/dev/null)/$ref_clean" 2>/dev/null)
        [[ -z "$abs_ref" ]] && continue
        if [ ! -f "$WEBROOT/$abs_ref" ]; then
            echo "[$NOW] ERROR: $rel_html: MISSING JS -> $ref (resolved: $abs_ref)" >> "$LOG_FILE"
            ISSUES=$((ISSUES + 1))
        fi
    done
done

# --- 4. Check sitemap.xml references ---
echo "[$NOW] Phase 4: Checking sitemap.xml references..." >> "$LOG_FILE"

if [ -f "$WEBROOT/sitemap.xml" ]; then
    while IFS= read -r url; do
        # Extract path from URL
        page_path=$(echo "$url" | grep -oP 'foya\.net\.cn/\K[^<]*')
        if [ -n "$page_path" ]; then
            # If path ends with /, it's a directory -> check for index.html
            if [[ "$page_path" == */ ]]; then
                if [ ! -f "$WEBROOT/${page_path}index.html" ] && [ ! -d "$WEBROOT/$page_path" ]; then
                    echo "[$NOW] ERROR: sitemap.xml lists non-existent directory: $page_path" >> "$LOG_FILE"
                    ISSUES=$((ISSUES + 1))
                fi
            elif [ ! -f "$WEBROOT/$page_path" ]; then
                echo "[$NOW] ERROR: sitemap.xml lists non-existent page: $page_path" >> "$LOG_FILE"
                ISSUES=$((ISSUES + 1))
            fi
        fi
    done < <(grep -oP '<loc>[^<]+</loc>' "$WEBROOT/sitemap.xml")
fi

# --- Summary ---
echo "[$NOW] Health check complete. Issues: $ISSUES, Auto-fixed: $FIXED" >> "$LOG_FILE"
echo "ISSUES=$ISSUES"
echo "FIXED=$FIXED"
