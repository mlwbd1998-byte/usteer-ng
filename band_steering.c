/*
 *   This program is free software; you can redistribute it and/or modify
 *   it under the terms of the GNU General Public License as published by
 *   the Free Software Foundation; either version 2 of the License.
 *
 *   This program is distributed in the hope that it will be useful,
 *   but WITHOUT ANY WARRANTY; without even the implied warranty of
 *   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 *   GNU General Public License for more details.
 *
 *   You should have received a copy of the GNU General Public License
 *   along with this program; if not, write to the Free Software
 *   Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA 02111-1307, USA.
 *
 *   Copyright (C) 2022 David Bauer <mail@david-bauer.net>
 */

#include "usteer.h"
#include "node.h"
#include <uci.h>
#include <string.h>
#include <stdio.h>
#include <stdlib.h>

struct usteer_band_steering_mac {
    uint8_t addr[6];
};

static struct usteer_band_steering_mac *whitelist_cache;
static size_t whitelist_cache_count;

static int
usteer_band_steering_mac_compare(const void *a, const void *b)
{
    const struct usteer_band_steering_mac *ma = a;
    const struct usteer_band_steering_mac *mb = b;

    return memcmp(ma->addr, mb->addr, 6);
}

static bool
usteer_band_steering_parse_mac(const char *str, uint8_t addr[6])
{
    unsigned int mac[6];
    char extra;
    int i;

    if (sscanf(str, "%2x:%2x:%2x:%2x:%2x:%2x%c",
               &mac[0], &mac[1], &mac[2],
               &mac[3], &mac[4], &mac[5],
               &extra) != 6)
        return false;

    for (i = 0; i < 6; i++) {
    if (mac[i] > 255)
        return false;

    addr[i] = (uint8_t)mac[i];
	}

    return true;
}

void
usteer_band_steering_whitelist_refresh(void)
{
    struct uci_context *ctx;
    struct uci_package *pkg = NULL;
    struct uci_element *e, *item;
    struct uci_section *s;
    struct uci_option *opt;
    struct usteer_band_steering_mac *new_cache = NULL;
    struct usteer_band_steering_mac *tmp;
    size_t new_count = 0;
    size_t unique_count = 0;
    size_t i;
    const char *device;
    const char *mode;
    const char *macfilter;

    ctx = uci_alloc_context();
    if (!ctx)
        return;

    if (uci_load(ctx, "wireless", &pkg))
        goto out;

    uci_foreach_element(&pkg->sections, e) {
        s = uci_to_section(e);

        if (strcmp(s->type, "wifi-iface"))
            continue;

        device = uci_lookup_option_string(ctx, s, "device");
        mode = uci_lookup_option_string(ctx, s, "mode");
        macfilter = uci_lookup_option_string(ctx, s, "macfilter");

        if (!device || strcmp(device, "radio1"))
            continue;

        if (!mode || strcmp(mode, "ap"))
            continue;

        if (!macfilter || strcmp(macfilter, "allow"))
            continue;

        opt = uci_lookup_option(ctx, s, "maclist");
        if (!opt || opt->type != UCI_TYPE_LIST)
            continue;

        uci_foreach_element(&opt->v.list, item) {
            tmp = realloc(new_cache,
                          (new_count + 1) * sizeof(*new_cache));
            if (!tmp)
                goto out;

            new_cache = tmp;

            if (!usteer_band_steering_parse_mac(
                    item->name, new_cache[new_count].addr))
                continue;

            new_count++;
        }
    }

    if (new_count)
        qsort(new_cache, new_count, sizeof(*new_cache),
              usteer_band_steering_mac_compare);

    for (i = 0; i < new_count; i++) {
        if (unique_count &&
            !memcmp(new_cache[unique_count - 1].addr,
                    new_cache[i].addr, 6))
            continue;

        if (unique_count != i)
            new_cache[unique_count] = new_cache[i];

        unique_count++;
    }

    new_count = unique_count;

    if (new_count != whitelist_cache_count ||
        (new_count &&
         memcmp(new_cache, whitelist_cache,
                new_count * sizeof(*new_cache)))) {
        free(whitelist_cache);
        whitelist_cache = new_cache;
        whitelist_cache_count = new_count;
        new_cache = NULL;
    }

out:
    free(new_cache);
    uci_free_context(ctx);
}

static bool
usteer_band_steering_whitelisted(const uint8_t *addr)
{
    size_t i;

    for (i = 0; i < whitelist_cache_count; i++) {
        if (!memcmp(whitelist_cache[i].addr, addr, 6))
            return true;
    }

    return false;
}
    
void usteer_band_steering_sta_update(struct sta_info *si)
{
	if (si->connected == STA_NOT_CONNECTED) {
		if (si->band_steering.signal_threshold != NO_SIGNAL) {
			si->band_steering.signal_threshold = NO_SIGNAL;
		}
		return;
	}
	if (si->node->freq >= 4000)
		return;
	if (!si->sta->seen_5ghz &&
    !usteer_band_steering_whitelisted(si->sta->addr))
    return;

	if (config.band_steering_signal_threshold)
	{
		if (si->connected != STA_NOT_CONNECTED && si->band_steering.signal_threshold == NO_SIGNAL)
		{
			si->band_steering.signal_threshold = si->signal;
			MSG(DEBUG, "band steering station " MAC_ADDR_FMT " (%s) set threshold %d\n", MAC_ADDR_DATA(si->sta->addr), usteer_node_name(si->node), si->band_steering.signal_threshold);
			return;
		}

		/* Adapt signal threshold to actual signal quality */
		if (si->signal < si->band_steering.signal_threshold) {
			si->band_steering.signal_threshold--;
			MSG(DEBUG, "band steering station " MAC_ADDR_FMT " (%s) reduce threshold %d, signal: %d\n", MAC_ADDR_DATA(si->sta->addr), usteer_node_name(si->node), si->band_steering.signal_threshold, si->signal);
		}
		if (si->signal < si->band_steering.signal_threshold + config.band_steering_signal_threshold)
			si->band_steering.below_snr = true;
	}
	if (si->signal < usteer_snr_to_signal(si->node, config.band_steering_min_snr))
		si->band_steering.below_snr = true;
}

bool usteer_band_steering_is_target(struct usteer_local_node *ln, struct usteer_node *node)
{
	if (&ln->node == node)
		return false;

	if (strcmp(ln->node.ssid, node->ssid))
		return false;

	if (node->freq < 4000)
		return false;

	if (!usteer_policy_node_below_max_assoc(node))
		return false;
	
	/* ToDo: Skip nodes with active load-kick */
	
	return true;
 }


static bool usteer_band_steering_has_target_iface(struct usteer_local_node *ln)
{
	struct usteer_node *node;

	for_each_local_node(node) {
		if (usteer_band_steering_is_target(ln, node))
			return true;
	}

	return false;
}

void usteer_band_steering_perform_steer(struct usteer_local_node *ln)
{
	unsigned int min_count = DIV_ROUND_UP(config.band_steering_interval, config.local_sta_update);
	struct sta_info *si;
	uint32_t disassoc_timer;
	uint32_t validity_period;

	if (!config.band_steering_interval)
		return;

	/* Band-Steering is only available on 2.4 GHz interfaces */
	if (ln->node.freq > 4000)
		return;

	/* Check if we have an interface we can steer to */
	if (!usteer_band_steering_has_target_iface(ln))
		return;

	/* Only steer every interval */
	if (ln->band_steering_interval < min_count) {
		ln->band_steering_interval++;
		return;
	}

	ln->band_steering_interval = 0;

	list_for_each_entry(si, &ln->node.sta_info, node_list) {
		/* Check if client supports 5Ghz */
		if (!si->sta->seen_5ghz &&
    !usteer_band_steering_whitelisted(si->sta->addr))
    continue;

		/* Check if client is eligable to be steerd */
		if (!usteer_policy_can_perform_roam(si))
			continue;

		/* Skip clients with insufficient SNR-state */
		if (si->band_steering.below_snr) {
			si->band_steering.below_snr = false;
			continue;
		}

		/* Skip if in validity period */
		if (current_time < si->roam_transition_request_validity_end)
			continue;

		if (si->bss_transition) {
			si->roam_transition_request_validity_end = current_time + 10000;
			validity_period = 10000 / usteer_local_node_get_beacon_interval(ln); /* ~ 10 seconds */
			if (si->sta->aggressiveness >= 2) {
				if (!si->kick_time)
					si->kick_time = current_time + config.roam_kick_delay;
				if (si->sta->aggressiveness >= 3)
					disassoc_timer = (si->kick_time - current_time) / usteer_local_node_get_beacon_interval(ln);
				else
					disassoc_timer = 0;
				usteer_ubus_band_steering_request(si, 0, true, disassoc_timer, true, validity_period);
			} else
				usteer_ubus_band_steering_request(si, 0, false, 0, true, validity_period);
		}

		si->band_steering.below_snr = false;
	}
}
