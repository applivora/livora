// MapLibre GL JS bridge for Flutter Web (Livora)
(function () {
  const _maps = {};

  // Helper to generate a GeoJSON polygon approximating a circle
  function createGeoJSONCircle(center, radiusInMeters, points = 64) {
    const coords = {
      latitude: center[1],
      longitude: center[0]
    };
    const km = radiusInMeters / 1000;
    const ret = [];
    const distanceX = km / (111.320 * Math.cos((coords.latitude * Math.PI) / 180));
    const distanceY = km / 110.574;

    for (let i = 0; i < points; i++) {
      const theta = (i / points) * (2 * Math.PI);
      const x = distanceX * Math.cos(theta);
      const y = distanceY * Math.sin(theta);
      ret.push([coords.longitude + x, coords.latitude + y]);
    }
    ret.push(ret[0]); // Close polygon
    return {
      type: 'Feature',
      geometry: {
        type: 'Polygon',
        coordinates: [ret]
      }
    };
  }

  // OpenStreetMap fallback style if no MapTiler key is provided
  function getOsmFallbackStyle() {
    return {
      version: 8,
      sources: {
        'osm-tiles': {
          type: 'raster',
          tiles: [
            'https://a.tile.openstreetmap.org/{z}/{x}/{y}.png',
            'https://b.tile.openstreetmap.org/{z}/{x}/{y}.png'
          ],
          tileSize: 256,
          attribution: '&copy; OpenStreetMap Contributors'
        }
      },
      layers: [
        {
          id: 'osm-tiles-layer',
          type: 'raster',
          source: 'osm-tiles',
          minzoom: 0,
          maxzoom: 19
        }
      ]
    };
  }

  window.LivoraMapLibre = {
    // Callback handlers registered by Flutter Web
    onLocationPicked: null,
    onMarkerClick: null,

    /**
     * Initializes a MapLibre GL JS map instance in the given DOM container.
     */
    initMap: function (containerId, options) {
      if (typeof maplibregl === 'undefined') {
        console.error('[MapLibre] maplibregl is not loaded');
        return;
      }

      const container = document.getElementById(containerId);
      if (!container) {
        console.error('[MapLibre] Container not found:', containerId);
        return;
      }

      // Cleanup existing map if any
      if (_maps[containerId]) {
        this.destroy(containerId);
      }

      const apiKey = options.apiKey || '';
      let style = options.style;
      if (!style) {
        if (apiKey && apiKey.trim().length > 0) {
          style = `https://api.maptiler.com/maps/streets-v2/style.json?key=${apiKey}`;
        } else {
          console.warn('[MapLibre] No MapTiler API Key provided, falling back to OSM raster style.');
          style = getOsmFallbackStyle();
        }
      }

      const center = (options.center && options.center.length === 2) 
        ? [options.center[1], options.center[0]] // incoming [lat, lng] -> [lng, lat]
        : [73.8567, 18.5204]; // Default Pune [lng, lat]

      const zoom = options.zoom || 12;

      const map = new maplibregl.Map({
        container: containerId,
        style: style,
        center: center,
        zoom: zoom,
        attributionControl: true
      });

      map.addControl(new maplibregl.NavigationControl({ visualizePitch: true }), 'top-right');

      _maps[containerId] = {
        map: map,
        markers: [],
        pickerMarker: null,
        circleSourceAdded: false,
        pendingCircle: null
      };

      // Location Picker Mode setup
      if (options.isPicker) {
        const pickerMarker = new maplibregl.Marker({
          color: '#2563EB',
          draggable: true
        })
          .setLngLat(center)
          .addTo(map);

        _maps[containerId].pickerMarker = pickerMarker;

        const notifyPicked = (lngLat) => {
          if (window.LivoraMapLibre.onLocationPicked) {
            window.LivoraMapLibre.onLocationPicked(containerId, lngLat.lat, lngLat.lng);
          }
        };

        pickerMarker.on('dragend', () => {
          notifyPicked(pickerMarker.getLngLat());
        });

        map.on('click', (e) => {
          pickerMarker.setLngLat(e.lngLat);
          notifyPicked(e.lngLat);
        });

        // Geolocate control
        const geolocate = new maplibregl.GeolocateControl({
          positionOptions: { enableHighAccuracy: true },
          trackUserLocation: false
        });
        map.addControl(geolocate, 'top-right');

        geolocate.on('geolocate', (e) => {
          const coords = [e.coords.longitude, e.coords.latitude];
          pickerMarker.setLngLat(coords);
          notifyPicked({ lat: e.coords.latitude, lng: e.coords.longitude });
        });
      }

      // If a circle was requested before style loaded
      map.on('load', () => {
        const entry = _maps[containerId];
        if (entry && entry.pendingCircle) {
          this.setCircle(
            containerId,
            entry.pendingCircle.center,
            entry.pendingCircle.radiusMeters,
            entry.pendingCircle.fillColor,
            entry.pendingCircle.strokeColor
          );
          entry.pendingCircle = null;
        }
        // Force resize to ensure correct dimensions in Flutter layout
        map.resize();
      });

      // Handle window resize
      window.addEventListener('resize', () => {
        if (_maps[containerId] && _maps[containerId].map) {
          _maps[containerId].map.resize();
        }
      });
    },

    /**
     * Renders or updates a search radius circle on the map.
     */
    setCircle: function (containerId, center, radiusMeters, fillColor, strokeColor) {
      const entry = _maps[containerId];
      if (!entry) return;
      const map = entry.map;

      // center is [lat, lng] -> convert to [lng, lat]
      const lngLat = [center[1], center[0]];

      if (!map.isStyleLoaded()) {
        entry.pendingCircle = { center, radiusMeters, fillColor, strokeColor };
        return;
      }

      const geojsonCircle = createGeoJSONCircle(lngLat, radiusMeters);

      if (map.getSource('circle-source')) {
        map.getSource('circle-source').setData(geojsonCircle);
      } else {
        map.addSource('circle-source', {
          type: 'geojson',
          data: geojsonCircle
        });

        map.addLayer({
          id: 'circle-fill',
          type: 'fill',
          source: 'circle-source',
          paint: {
            'fill-color': fillColor || '#3B82F6',
            'fill-opacity': 0.15
          }
        });

        map.addLayer({
          id: 'circle-stroke',
          type: 'line',
          source: 'circle-source',
          paint: {
            'line-color': strokeColor || '#2563EB',
            'line-width': 2
          }
        });
        entry.circleSourceAdded = true;
      }
    },

    /**
     * Adds markers to the map.
     */
    setMarkers: function (containerId, markersList) {
      const entry = _maps[containerId];
      if (!entry) return;

      // Clear existing markers
      entry.markers.forEach((m) => m.remove());
      entry.markers = [];

      markersList.forEach((m) => {
        const popup = new maplibregl.Popup({ offset: 25 }).setHTML(`
          <div style="font-family: sans-serif; padding: 4px; min-width: 120px;">
            <strong style="font-size: 13px; color: #1E293B;">${m.title || ''}</strong>
            <div style="font-size: 11px; color: ${m.color || '#3B82F6'}; font-weight: bold; margin-top: 2px;">${m.type || ''}</div>
          </div>
        `);

        const marker = new maplibregl.Marker({
          color: m.color || '#3B82F6'
        })
          .setLngLat([m.lng, m.lat])
          .setPopup(popup)
          .addTo(entry.map);

        marker.getElement().addEventListener('click', () => {
          if (window.LivoraMapLibre.onMarkerClick) {
            window.LivoraMapLibre.onMarkerClick(containerId, m.id);
          }
        });

        entry.markers.push(marker);
      });
    },

    /**
     * Moves the camera to the specified coordinates.
     */
    flyTo: function (containerId, lat, lng, zoom) {
      const entry = _maps[containerId];
      if (!entry || !entry.map) return;
      entry.map.flyTo({
        center: [lng, lat],
        zoom: zoom || entry.map.getZoom(),
        essential: true
      });
      if (entry.pickerMarker) {
        entry.pickerMarker.setLngLat([lng, lat]);
      }
    },

    /**
     * Cleanly removes map and references.
     */
    destroy: function (containerId) {
      const entry = _maps[containerId];
      if (entry) {
        if (entry.markers) {
          entry.markers.forEach((m) => m.remove());
        }
        if (entry.pickerMarker) {
          entry.pickerMarker.remove();
        }
        if (entry.map) {
          entry.map.remove();
        }
        delete _maps[containerId];
      }
    }
  };
})();
